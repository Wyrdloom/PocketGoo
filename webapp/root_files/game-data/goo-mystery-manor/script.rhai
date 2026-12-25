// Goo Mystery Manor. Rooms are numbered from the bottom left, three to a floor: 0 to 2 are the cellars, 3 to 5 the ground
// floor, 6 to 8 the middle floor, and 9 to 11 the top. Hours are 0 to 2, for seven, eight, and nine.
//
// `m` is the mystery: its goos (`c` is who, `at` where they say they were at each hour, `lie` the hour they fib about or -1,
// `real` where they really were), who, where, when, and why it was done, its rooms in the order they open, its locks,
// and its clues. Every clue is true. A clue's `k` says what it's about, and `rule_out` is all that any of them can tell.
// Goos only fib about where they were, once each, and a clue always shows it.
// Cards are "c" and a clue's number, or "g" and a goo's, for their story.

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade", off: "off", good: "good", bad: "bad", button_ink: "button_ink" } }
fn hours() { ["seven", "eight", "nine"] }
fn room_name(r) { content("room_names")[r] }
// "Gallery" for "Portrait Gallery", where there's little room
fn short_name(r) { let name = room_name(r); if name.len() > 12 { name.split(" ")[1] } else { name } }
fn capital(words) { words.sub_string(0, 1).to_upper() + words.sub_string(1) }
fn crime_of(i) { let a = content("crimes"); if i < a.len() { a[i] } else { content("crimes2")[i - a.len()] } }
fn why_of(m, a) { let i = m.reasons[a]; if i < 10 { crime_of(m.crime).why[i] } else { content("pool")[i - 10] } }
fn beside(r) { let all = []; if r % 3 > 0 { all.push(r - 1); } if r % 3 < 2 { all.push(r + 1); } if r > 2 { all.push(r - 3); } if r < 9 { all.push(r + 3); } all }

fn start(puzzle) {
    let game = #{
        mode: "menu", m: #{}, folk: [], n: 0, open: [], cards: [], asked: [], shown: [], marks: (), pick: #{ who: -1, where: -1, why: -1 }, stars: 3, spent: #{}, best: #{}, next: [1, 1, 1], size: 0, typed: "",
        look: (), p: (), lock: -1, who: -1, page: 0, at: 0, help: false, tip: "", hinted: ["", 0], tried: 0, steps: [],
        px: 8.0, pv: 1.0, tx: 8.0, tv: 1.0, far: 1.0, tfar: 1.0, near: 0.0, nx: 0.0, me: #{ room: 4, x: 0.0, z: 1.3, to: 4, tox: 0.0, toz: 1.3, hop: 1.0, turn: 0.0 }, then: "", glow: #{}, down: (),
        talk: [], said: 0, quiet: 0.0, after: "", note: "", note_time: 0.0, time: 0.0, spin: 0.0
    };
    game.begin(1);
    game
}

/* ---- What a clue rules out. `left` has what's still possible: who, where (all 12 rooms), when, and why ---- */

fn row_of(n, v) { let a = []; for i in 0..n { a.push(v); } a }
fn all_left(m) {
    let where = []; for r in 0..12 { where.push(m.rooms.contains(r)); }
    #{ who: row_of(m.goos.len(), true), where: where, when: row_of(3, true), why: row_of(m.reasons.len(), true) }
}
// The one that's left of a list, or -1
fn only(list) { let one = -1; for i in 0..list.len() { if list[i] { if one >= 0 { return -1; } one = i; } } one }
fn how_many(list) { let n = 0; for v in list { if v { n += 1; } } n }
fn total(left) { how_many(left.who) + how_many(left.where) + how_many(left.when) + how_many(left.why) }
fn just(list, i) { for k in 0..list.len() { if k != i { list[k] = false; } } list }

// A goo was in a room at an hour. Whoever did it was alone, so either it was them, or it wasn't done there.
fn seat_rule(left, g, r, t) {
    if only(left.when) == t {
        if !left.where[r] { left.who[g] = false; }
        else if !left.who[g] { left.where[r] = false; }
        else if only(left.who) == g { left.where = just(left.where, r); }
        else if only(left.where) == r { left.who = just(left.who, g); }
    } else {
        let one = only(left.who);
        if one == g && !left.where[r] || one >= 0 && one != g && only(left.where) == r { left.when[t] = false; }
    }
    left
}
fn rule_out(m, c, left) {
    let k = c.k;
    if k == "stuff" { let has = content("stuff")[c.n][2]; for r in 0..12 { if !has.contains(r) { left.where[r] = false; } } }
    else if k == "storey" { for r in 0..12 { if r / 3 != c.n { left.where[r] = false; } } }
    else if k == "side" { for r in 0..12 { if r % 3 != c.n { left.where[r] = false; } } }
    else if k == "shut" { if c.at == () || only(left.when) == c.at { left.where[c.r] = false; } else if only(left.where) == c.r { left.when[c.at] = false; } }
    else if k == "mark" || k == "unmark" { for g in 0..left.who.len() { if (m.goos[g].mark == c.n) != (k == "mark") { left.who[g] = false; } } }
    else if k == "trace" || k == "untrace" { for g in 0..left.who.len() { if (m.goos[g].trace == c.n) != (k == "trace") { left.who[g] = false; } } }
    else if k == "whole" { for t in 0..c.at + 1 { left.when[t] = false; } }
    else if k == "gone" { for t in c.at..3 { left.when[t] = false; } }
    else if k == "note" { for a in 0..left.why.len() { if !c.of.contains(a) { left.why[a] = false; } } }
    else if k == "never" { if only(left.who) == c.g { left.why[c.a] = false; } else if only(left.why) == c.a { left.who[c.g] = false; } }
    else if k == "seat" { left = seat_rule(left, c.g, c.r, c.at); }
    else if k == "says" {
        let can = false;
        for t in 0..3 { let r = c.where[t]; if r >= 0 { left = seat_rule(left, c.g, r, t); } if left.when[t] && (r < 0 || left.where[r]) { can = true; } }
        if !can { left.who[c.g] = false; }
    }
    left
}
// What a card says. Once a fib was shown, they won't say where they were at that hour, innocent or not.
fn card_of(m, id, shown) {
    let i = parse_int(id.sub_string(1));
    if id.starts_with("c") { return m.clues[i]; }
    let g = m.goos[i]; let where = g.at;
    if shown && g.lie >= 0 { where[g.lie] = -1; }
    #{ k: "says", g: i, where: where }
}
fn all_cards(m) { let all = []; for i in 0..m.clues.len() { all.push("c" + i); } for i in 0..m.goos.len() { all.push("g" + i); } all }
// Goes from clue to clue as a person would, until nothing more can be ruled out. `steps` are the cards that told something, in order.
fn solve(m) {
    let left = all_left(m); let steps = []; let ids = all_cards(m); let cards = []; for id in ids { cards.push(card_of(m, id, true)); }
    let more = true;
    while more {
        more = false;
        for i in 0..cards.len() {
            let before = total(left); let after = rule_out(m, cards[i], left);
            if total(after) < before { steps.push([ids[i], left, after]); left = after; more = true; }
        }
    }
    #{ left: left, steps: steps }
}
fn is_solved(left) { only(left.who) >= 0 && only(left.where) >= 0 && only(left.when) >= 0 && only(left.why) >= 0 }
// Whether a clue shows that a goo's story isn't true
fn clashes(m, c, g) {
    let at = m.goos[g].at;
    if c.k == "shut" { for t in 0..3 { if at[t] == c.r && (c.at == () || c.at == t) { return true; } } }
    c.k == "seat" && c.g == g && at[c.at] >= 0 && at[c.at] != c.r
}

/* ---- Making a mystery ---- */

fn make(plan) {
    let size = (plan.number - 7) % 3; let crime = parse_int(plan.crime);
    let rooms = [4]; while rooms.len() < [5, 8, 12][size] { let r = pick(beside(pick(rooms))); if !rooms.contains(r) { rooms.push(r); } }
    // Whoever did it shares their print, or what they left behind, with somebody else
    let cast = content("cast"); let by = pick(["mark", "trace"]); let who = random(12); let folk = [who]; let same = [];
    for i in 0..12 { if i != who && cast[i][by] == cast[who][by] { same.push(i); } }
    same = shuffled(same); folk.push(same[0]); if size == 2 && same.len() > 1 { folk.push(same[1]); }
    for i in shuffled([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]) { if folk.len() < 4 + size && !folk.contains(i) { folk.push(i); } }
    folk = shuffled(folk);
    let where = pick(rooms); let when = random(3); let reasons = [0, 1, 2]; let spare = shuffled([10, 11, 12, 13, 14, 15, 16, 17, 18]); for i in 0..size { reasons.push(spare[i]); }
    reasons = shuffled(reasons); let why = random(reasons.len());
    let goos = []; let guilty = 0;
    for i in 0..folk.len() {
        let c = folk[i]; if c == who { guilty = i; }
        let at = []; for t in 0..3 { let r = pick(rooms); while t == when && c != who && r == where { r = pick(rooms); } at.push(if t == when && c == who { where } else { r }); }
        goos.push(#{ c: c, mark: cast[c].mark, trace: cast[c].trace, at: at, lie: -1, real: -1, stand: if i < 2 { rooms[i] } else { pick(rooms) } });
    }
    let m = #{ size: size, crime: crime, free: if size == 2 { 3 } else { 2 }, rooms: rooms, goos: goos, who: guilty, where: where, when: when, reasons: reasons, why: why, clues: [], locks: [] };
    // Who fibs, and about what: a room that was empty then, so that a clue can show it
    let fibs = [guilty]; for i in shuffled(row_numbers(goos.len())) { if fibs.len() < [2, 2, 3][size] && i != guilty { fibs.push(i); } }
    let empty = []; for r in rooms { let free = r != where; for g in goos { if g.at[when] == r { free = false; } } if free { empty.push(r); } }
    empty = shuffled(empty); if empty.len() < fibs.len() { return (); }
    if when > 0 { m.clues.push(#{ k: "whole", at: when - 1 }); }
    if when < 2 { m.clues.push(#{ k: "gone", at: when + 1 }); }
    for i in 0..fibs.len() {
        let g = fibs[i]; let real = goos[g].at[when];
        m.goos[g].lie = when; m.goos[g].real = real; m.goos[g].at[when] = empty[i];
        m.clues.push(if g != guilty && random(2) == 0 { #{ k: "seat", g: g, r: real, at: when } } else { #{ k: "shut", r: empty[i], at: when } });
    }
    m.clues.push(#{ k: by, n: cast[who][by] });
    // Why: a page that leaves a few reasons, and what rules the others out
    let others = []; for a in shuffled(row_numbers(reasons.len())) { if a != why { others.push(a); } }
    if random(2) == 0 {
        let few = others.extract(0, if size == 2 { 2 } else { 1 });
        m.clues.push(#{ k: "note", of: shuffled([why] + few) });
        for a in few { m.clues.push(#{ k: "never", g: guilty, a: a }); }
    } else {
        let cut = max(others.len() / 2, 1);
        m.clues.push(#{ k: "note", of: shuffled([why] + others.extract(0, cut)) }); m.clues.push(#{ k: "note", of: shuffled([why] + others.extract(cut)) });
    }
    // Where, and who: more clues until it can all be worked out
    let hints = shuffled([#{ k: "storey", n: where / 3 }, #{ k: "side", n: where % 3 }]);
    let kinds = content("stuff"); for i in 0..kinds.len() { if kinds[i][2].contains(where) { hints.insert(random(3), #{ k: "stuff", n: i }); } }
    let fine = false;
    for turn in 0..14 {
        let left = solve(m).left;
        if is_solved(left) { fine = true; break; }
        if only(left.when) < 0 { return (); }
        let add = ();
        if only(left.where) < 0 && !hints.is_empty() { let c = hints.pop(); if total(rule_out(m, c, left)) == total(left) { continue; } add = c; }
        else if only(left.where) < 0 {
            for r in rooms { if r != where && left.where[r] && empty.contains(r) { add = #{ k: "shut", r: r, at: when }; } }
            // (Somebody's in it, so it takes ruling them out)
            if add == () { for g in 0..goos.len() { if g != guilty && left.who[g] && add == () { add = if m.goos[g].mark != m.goos[guilty].mark { #{ k: "unmark", n: m.goos[g].mark } } else { #{ k: "untrace", n: m.goos[g].trace } }; } } }
        } else {
            for g in 0..goos.len() { if g != guilty && left.who[g] && add == () { add = #{ k: "seat", g: g, r: goos[g].at[when], at: when }; } }
        }
        if add == () { return (); }
        m.clues.push(add);
    }
    if !fine { return (); }
    // Gossip: some of what rules a reason out is told by somebody else
    for i in 0..m.clues.len() { if m.clues[i].k == "never" && random(2) == 0 { let g = random(goos.len()); let has = g == guilty; for c in m.clues { if c.by == g { has = true; } } if !has { m.clues[i].by = g; } } }
    if !place_clues(m) { return (); }
    m = placed(m);
    // What keeps the other rooms shut, no kind twice before all were used
    let kinds = []; while kinds.len() < 14 { kinds += shuffled(["gears", "picture", "tune", "scales", "light", "lift", "eyes"]); }
    let many = [3, 5, 8][size]; let double = if size == 0 { -1 } else { 1 + random(many - 1) }; let i = m.free;
    for n in 0..many { let to = [rooms[i]]; i += 1; if n == double { to.push(rooms[i]); i += 1; } m.locks.push(#{ kind: kinds[n], to: to, p: puzzle_of(kinds[n], size) }); }
    m
}
fn row_numbers(n) { let a = []; for i in 0..n { a.push(i); } a }
// Whether there's room for every clue, three to a room
fn place_clues(m) { let n = 0; for c in m.clues { if c.by == () { n += 1; } } n <= m.rooms.len() * 3 }
// Every room gets a clue or a goo, and what's left over goes anywhere there's a place
fn placed(m) {
    let used = row_of(12, 0); let need = []; let folk = row_of(12, 0);
    for g in m.goos { folk[g.stand] += 1; }
    for r in m.rooms { if folk[r] == 0 { need.push(r); } }
    need.insert(0, m.rooms[0]);
    let list = []; for i in 0..m.clues.len() { if m.clues[i].by == () { list.push(i); } }
    list = shuffled(list);
    // (More true things, about hours and goos that don't matter as much)
    while list.len() < need.len() {
        let t = (m.when + 1 + random(2)) % 3; let g = random(m.goos.len()); let r = m.goos[g].at[t];
        list.push(m.clues.len()); m.clues.push(#{ k: "seat", g: g, r: r, at: t });
    }
    for i in list {
        let r = if need.is_empty() { let o = pick(m.rooms); while used[o] > 2 { o = pick(m.rooms); } o } else { need.remove(0) };
        m.clues[i].room = r; used[r] += 1;
    }
    m
}

/* ---- Puzzles that open rooms. Each is made with its answer in it, and `hard` is from 0 to 2 ---- */

fn puzzle_of(kind, hard) {
    switch kind {
        "gears" => make_gears(hard), "picture" => make_picture(), "tune" => make_tune(hard), "scales" => make_scales(hard), "light" => make_light(hard), "lift" => make_lift(hard), _ => make_eyes(hard)
    }
}
fn make_gears(hard) {
    // (Pegs have to be far enough apart to tap)
    let p = (); for go_on in 0..80 { p = gears_once(3 + min(hard, 1)); if p.one >= 0.038 && p.near > 2 { break; } } p
}
fn gears_once(n) {
    let r = [2]; let near = 9; for i in 0..n + 1 { r.push(1 + random(3)); near = min(near, r[i] + r[i + 1]); }
    let at = [[0.0, 0.0]]; let x = 0.0; let y = 0.0; let up = if random(2) == 0 { 1.0 } else { -1.0 };
    for i in 1..r.len() { let d = r[i - 1] + r[i]; let a = 0.65 + random() * 0.2; x += d * cos(a); y += d * sin(a) * up; up = -up; at.push([x, y]); }
    let low = 0.0; let high = 0.0; for p in at { low = min(low, p[1]); high = max(high, p[1]); }
    let one = min(0.8 / (x + r[0] + r[r.len() - 1]), 0.6 / (high - low + 6.0));
    let mid = (low + high) / 2.0; let left = 0.5 - (x + r[r.len() - 1] - r[0]) * one / 2.0;
    for i in 0..at.len() { at[i] = [left + at[i][0] * one, 0.82 + (at[i][1] - mid) * one]; }
    let now = row_of(r.len(), 0); now[0] = r[0]; now[r.len() - 1] = r[r.len() - 1];
    #{ r: r, at: at, one: one, now: now, near: near }
}
fn make_picture() { let now = row_numbers(9); while how_many_home(now) > 2 { now = shuffled(now); } #{ art: random(4), now: now, sel: -1 } }
fn how_many_home(now) { let n = 0; for i in 0..9 { if now[i] == i { n += 1; } } n }
fn make_tune(hard) {
    let notes = []; let last = -1; for i in 0..if hard == 0 { 6 } else { 9 } { let n = random(6); while n == last { n = random(6); } notes.push(n); last = n; }
    #{ notes: notes, order: shuffled([0, 1, 2]), done: 0, last: -1 }
}
fn make_scales(hard) {
    let all = shuffled([1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12]).extract(0, 5 + hard); let need = []; let sum = 0;
    for i in 0..all.len() { need.push(i < 3 + hard / 2); if need[i] { sum += all[i]; } }
    // (In a new order, with the answer still beside each)
    let order = shuffled(row_numbers(all.len())); let w = []; let sol = []; for i in order { w.push(all[i]); sol.push(need[i]); }
    #{ w: w, sol: sol, on: row_of(all.len(), false), box: sum }
}
// Ways are 0 right, 1 down, 2 left, 3 up. Mirror 1 is "/" and 2 is "\"
fn bounced(way, mirror) { if mirror == 1 { [3, 2, 1, 0][way] } else { [1, 0, 3, 2][way] } }
fn make_light(hard) {
    let n = if hard == 2 { 6 } else { 5 };
    for go_on in 0..60 {
        let grid = table(n, n, 0); let been = table(n, n, false); let row = random(n); let r = row; let c = -1; let way = 0; let sol = []; let fine = true;
        let bends = 2 + hard + random(2);
        for b in 0..bends + 1 {
            let steps = 1 + random(3);
            for s in 0..steps {
                r += [0, 1, 0, -1][way]; c += [1, 0, -1, 0][way];
                if r < 0 || c < 0 || r >= n || c >= n || been[r][c] { fine = false; break; }
                been[r][c] = true;
            }
            if !fine { break; }
            if b < bends { let kind = 1 + random(2); grid[r][c] = kind; sol.push([r, c, kind]); way = bounced(way, kind); } else { grid[r][c] = 3; }
        }
        if !fine { continue; }
        for i in 0..2 + hard { let a = random(n); let b = random(n); if !been[a][b] && grid[a][b] == 0 { grid[a][b] = 1 + random(2); } }
        let wrong = random(sol.len());
        for i in 0..sol.len() { if i == wrong || random(2) == 0 { grid[sol[i][0]][sol[i][1]] = 3 - sol[i][2]; } }
        let p = #{ n: n, row: row, grid: grid, sol: sol }; if !beam(p).hit { return p; }
    }
    #{ n: 5, row: 2, grid: [[0, 0, 0, 0, 3], [0, 0, 0, 0, 0], [0, 0, 0, 0, 2], [0, 0, 0, 0, 0], [0, 0, 0, 0, 0]], sol: [[2, 4, 1]] }
}
// The squares the light goes over, and whether it ends at the crystal
fn beam(p) {
    let r = p.row; let c = 0; let way = 0; let all = [[r, -1]];
    for i in 0..60 {
        if r < 0 || c < 0 || r >= p.n || c >= p.n { all.push([r, c]); return #{ way: all, hit: false }; }
        let what = p.grid[r][c]; if what > 0 { all.push([r, c]); }
        if what == 3 { return #{ way: all, hit: true }; }
        if what > 0 { way = bounced(way, what); }
        r += [0, 1, 0, -1][way]; c += [1, 0, -1, 0][way];
    }
    #{ way: all, hit: false }
}
fn make_lift(hard) {
    for i in 0..80 {
        let two = pick([[3, 2], [4, 3], [5, 3], [5, 2], [4, 1]]); let p = #{ up: two[0], down: two[1], now: random(10), to: random(10) }; let n = lift_way(p).len();
        if n >= 3 + hard && n <= 5 + hard * 2 { return p; }
    }
    #{ up: 3, down: 2, now: 0, to: 5 }
}
// The shortest way: 1 for up, -1 for down
fn lift_way(p) {
    if p.now == p.to { return []; }
    let from = row_of(10, ()); from[p.now] = [-1, 0]; let list = [p.now]; let i = 0;
    while i < list.len() {
        let f = list[i]; i += 1;
        for s in [1, -1] {
            let t = f + if s > 0 { p.up } else { -p.down };
            if t < 0 || t > 9 || from[t] != () { continue; }
            from[t] = [f, s];
            if t == p.to { let way = []; let a = t; while a != p.now { way.insert(0, from[a][1]); a = from[a][0]; } return way; }
            list.push(t);
        }
    }
    []
}
// `todo` is which portraits still need a tap. Two taps are none, so there's always a way.
fn make_eyes(hard) {
    let p = #{ up: row_of(9, false), todo: row_of(9, false) };
    for i in shuffled(row_numbers(9)).extract(0, 3 + hard) { p = woken(p, i); }
    p
}
fn woken(p, i) {
    p.todo[i] = !p.todo[i];
    for j in 0..9 { if abs(i / 3 - j / 3) + abs(i % 3 - j % 3) < 2 { p.up[j] = !p.up[j]; } }
    p
}
fn puzzle_done(kind, p) {
    switch kind {
        "gears" => p.now == p.r, "picture" => how_many_home(p.now) == 9, "tune" => p.done >= p.notes.len(), "light" => beam(p).hit, "lift" => p.now == p.to, "eyes" => how_many(p.up) == 0,
        _ => { let sum = 0; for i in 0..p.w.len() { if p.on[i] { sum += p.w[i]; } } sum == p.box }
    }
}
// The next right move: the spots to press, and the two words its hint tells
fn puzzle_next(kind, p) {
    switch kind {
        "gears" => { for i in 1..p.r.len() - 1 { if p.now[i] != p.r[i] { let taps = []; for k in 0..(p.r[i] - p.now[i] + 4) % 4 { taps.push("peg " + i); } return [taps, i, 0]; } } }
        "picture" => { for i in 0..9 { if p.now[i] != i { for j in 0..9 { if p.now[j] == i { return [["bit " + i, "bit " + j], i / 3 + 1, i % 3 + 1]; } } } } }
        "tune" => { let i = p.done; return [["key " + p.notes[i]], ["star", "moon", "drop", "leaf", "heart", "sun"][p.notes[i]], ["one crown", "two crowns", "three crowns"][i / (p.notes.len() / 3)]]; }
        "scales" => { for i in 0..p.w.len() { if p.on[i] != p.sol[i] { return [["weight " + i], p.box, 0]; } } }
        "light" => { for i in 0..p.sol.len() { let s = p.sol[i]; if p.grid[s[0]][s[1]] != s[2] { return [["mirror " + (s[0] * p.n + s[1])], i + 1, 0]; } } }
        "lift" => { let way = lift_way(p); return [[if way[0] > 0 { "cord up" } else { "cord down" }], if way.len() == 1 { "one pull" } else { "" + way.len() + " pulls" }, 0]; }
        _ => { for i in 0..9 { if p.todo[i] { return [["face " + i], how_many(p.todo), i / 3 + 1]; } } }
    }
    [[], 0, 0]
}

/* ---- Beginning a mystery, and what's been found ---- */

fn begin(n) {
    let m = make_level(n);
    this.n = n; let cast = content("cast"); this.folk = [];
    for i in 0..m.goos.len() {
        let c = cast[m.goos[i].c]; m.goos[i].mark = c.mark; m.goos[i].trace = c.trace;
        this.folk.push(#{ id: c.id, name: c.name, color: c.color, ink: c.ink, mark: c.mark, trace: c.trace, wears: c.wears, eyes: c.eyes });
    }
    let used = []; for r in 0..12 { used.push([false, false, false]); }
    for i in 0..m.clues.len() {
        let c = m.clues[i]; if c.by != () { continue; }
        let s = switch way_of(c) { "turn" => 0, "dust" => 1, _ => 2 }; while used[c.room][s] { s = (s + 1) % 3; }
        used[c.room][s] = true; m.clues[i].slot = s;
    }
    for i in 0..m.locks.len() { if m.locks[i].p == () { m.locks[i].p = puzzle_of(m.locks[i].kind, m.size); } }
    this.m = m; this.open = m.rooms.extract(0, m.free); this.cards = []; this.asked = []; this.shown = []; this.marks = all_left(m); this.pick = #{ who: -1, where: -1, why: -1 };
    this.stars = 3; this.tried = 0; this.steps = []; this.look = (); this.p = (); this.lock = -1; this.who = -1; this.page = 0; this.at = 0; this.tip = ""; this.hinted = ["", 0]; this.glow = #{}; this.then = ""; this.after = "";
    this.mode = "house"; this.me = #{ room: 4, x: 0.0, z: 1.3, to: 4, tox: 0.0, toz: 1.3, hop: 1.0, turn: 0.0 };
    this.near = 0.0; this.far = 1.0; this.tfar = 0.0; this.see(4); this.px = 8.0; this.pv = 1.5; this.note = "";
    let lines = content("tale")["case " + n];
    this.say_lines(lines ?? [["otto", crime_of(m.crime).first]]);
}
fn see(r) { this.tx = (r % 3) * 5.0 + 3.0; this.tv = (r / 3) * 1.0; this.tfar = 0.0; }
// How a clue is found: turned around, dusted, or read
fn way_of(c) { switch c.k { "stuff" | "trace" | "storey" => "turn", "mark" | "unmark" => "dust", _ => "read" } }
fn has(id) { this.cards.contains(id) }
fn unfound(r) { let n = 0; for i in 0..this.m.clues.len() { let c = this.m.clues[i]; if c.by == () && c.room == r && !this.has("c" + i) { n += 1; } } n }
fn lock_for(r) { for i in 0..this.m.locks.len() { if this.m.locks[i].to.contains(r) { return i; } } -1 }
fn can_open(i) { let to = this.m.locks[i].to; if this.open.contains(to[0]) { return false; } for r in beside(to[0]) { if this.open.contains(r) { return true; } } false }
fn learn(i) { let id = "c" + i; if !this.has(id) { this.cards.push(id); } this.at = place_in(this.cards, id); sound("clue"); }
fn place_in(list, one) { for i in 0..list.len() { if list[i] == one { return i; } } -1 }
fn note_down(words) { this.note = words; this.note_time = 3.2; }

// Our goo goes by the way goos do: through the floor, and up again somewhere else
fn walk(r, x, z, then) {
    let me = this.me;
    me.to = r; me.tox = x; me.toz = z; me.hop = 0.0; me.up = false; this.me = me; this.then = then;
}
fn slot_place(s) { [[-1.45, 1.15, -1.35], [1.45, 1.15, -1.35], [0.0, 1.6, -2.0]][s] }

fn touch(id) {
    let words = id.split(" ");
    let r = parse_int(words[1]);
    if words[0] == "thing" { let s = parse_int(words[2]); let p = slot_place(s); this.walk(r, p[0] * 0.75, -0.2, "thing " + r + " " + s); this.see(r); }
    else if words[0] == "goo" { let g = this.m.goos[r]; let p = this.stand_of(r); this.walk(g.stand, p[0] + if p[0] > 0.0 { -1.0 } else { 1.0 }, p[1] + 0.3, id); }
    else if words[0] == "lock" { this.then_do(id); }
}
fn then_do(what) {
    let words = what.split(" "); let i = if words.len() > 1 { parse_int(words[1]) } else { 0 };
    switch words[0] {
        "thing" => {
            let s = parse_int(words[2]);
            for k in 0..this.m.clues.len() { let c = this.m.clues[k]; if c.by == () && c.room == i && c.slot == s { if this.has("c" + k) { this.at = place_in(this.cards, "c" + k); this.mode = "card"; sound("tap"); } else { this.look_at(k); } return; } }
            this.note_down(content("rooms")[i][4][s][1]); sound("tap");
        }
        "goo" => this.meet(i),
        "lock" => {
            if !this.can_open(i) { let to = this.m.locks[i].to[0]; sound("creak"); this.note_down("There's no way to the " + room_name(to) + " yet."); return; }
            this.lock = i; this.p = this.m.locks[i].p; this.mode = "puzzle"; sound("creak");
            if this.m.locks[i].kind == "picture" { this.p.sel = -1; }
        }
        "end" => { this.mode = "end"; this.page = 0; sound("won"); fireworks(["gold", "hero", "moon", "button"], 0.5); }
        "ask" => { this.mode = "ask"; }
        "house" => { this.mode = "house"; }
    }
}
// `stand_of` keeps two goos in one room apart
fn stand_of(g) { let n = 0; for i in 0..g { if this.m.goos[i].stand == this.m.goos[g].stand { n += 1; } } [[0.85, 1.0], [-0.95, 1.2], [1.9, 1.95], [-1.95, 1.95], [0.0, 0.1], [0.1, 1.95]][n] }

fn look_at(k) {
    let c = this.m.clues[k]; let way = way_of(c);
    if way == "read" { this.learn(k); this.mode = "card"; return; }
    this.mode = way; sound("tap");
    this.look = if way == "turn" { #{ c: k, yaw: 0.0, tilt: 0.0, seen: 0.0 } } else { #{ c: k, dust: table(12, 12, 0), rubs: 0 } };
}
fn found_it() { let k = this.look.c; this.look = (); this.learn(k); this.mode = "card"; burst(0.5, 0.7, "gold", 18); }
fn turned(by, down) { this.look.yaw += by; this.look.tilt = limit(this.look.tilt + down, -50.0, 50.0); }
// How squarely the mark on its back looks at us
fn facing() { let a = this.look.yaw / 57.3; let b = this.look.tilt / 57.3; -cos(a) * cos(b) }
fn rub(x, y) {
    let c = ((x - 0.14) / 0.06).floor().to_int(); let r = ((y - 0.44) / 0.06).floor().to_int(); let more = false;
    for a in r - 1..r + 2 { for b in c - 1..c + 2 { if a >= 0 && b >= 0 && a < 12 && b < 12 && this.look.dust[a][b] == 0 { this.look.dust[a][b] = 1; more = true; } } }
    if more { sound("dust"); let n = 0; for row in this.look.dust { for v in row { n += v; } } if n >= 100 { this.found_it(); } }
}

/* ---- Goos, their stories, and what doesn't fit ---- */

fn story_lines(g) {
    let all = []; let at = this.m.goos[g].at; let id = this.folk[g].id; let words = "";
    for t in 0..3 { let part = if at[t] < 0 { "At " + hours()[t] + ", I'd rather not say." } else { "At " + hours()[t] + " I was in the " + room_name(at[t]) + "." }; words += if t > 0 { " " + part } else { part }; }
    [[id, words]]
}
fn cast_of(g) { content("cast")[this.m.goos[g].c] }
fn meet(g) {
    this.who = g; this.mode = "ask"; this.near = max(this.near, 0.01); sound("voice" + g % 3);
    if !this.asked.contains(g) { this.asked.push(g); this.cards.push("g" + g); this.say_lines([[this.folk[g].id, this.cast_of(g).hi]] + this.story_lines(g)); }
}
fn ask_why() {
    let g = this.who; let lines = [];
    for i in 0..this.m.clues.len() { let c = this.m.clues[i]; if c.by == g { if !this.has("c" + i) { this.learn(i); } lines.push([this.folk[g].id, clue_text(this.m, this.folk, c) + " " + clue_so(this.m, this.folk, c)]); } }
    if lines.is_empty() { lines.push([this.folk[g].id, this.cast_of(g).hum]); }
    this.say_lines(lines); sound("voice" + g % 3);
}
fn paper_cards() { let all = []; for id in this.cards { if id.starts_with("c") { all.push(id); } } all }
fn show_to(id) {
    let g = this.who; let c = card_of(this.m, id, false); let one = this.cast_of(g); let me = this.folk[g].id;
    this.mode = "ask"; this.at = place_in(this.cards, id);
    if !this.shown.contains(g) && clashes(this.m, c, g) {
        this.shown.push(g); sound("caught"); burst(0.5, 0.5, "gold", 16);
        let lie = this.m.goos[g].lie;
        let was = room_name(this.m.goos[g].at[lie]);
        this.say_lines([["you", "You weren't in the " + was + " at " + hours()[lie] + "!"], [me, one.secret]]);
        return;
    }
    this.say_lines([[me, one.shrug]]); sound("voice" + g % 3);
}

/* ---- What clues say ---- */

fn fill_in(words, map) { for k in map.keys() { words.replace("{" + k + "}", "" + map[k]); } words }
fn storey_name(n) { ["in the cellars", "on the ground floor", "on the middle floor", "at the top of the house"][n] }
fn side_name(n) { ["on the left side", "in the middle", "on the right side"][n] }
fn reasons_of(m, list) { let words = ""; for i in 0..list.len() { words += if i > 0 { ", or " } else { "" }; words += why_of(m, list[i])[0]; } words }
fn clue_title(m, folk, id, c) {
    if c.k == "says" { return folk[c.g].name + "'s story"; }
    if c.by != () { return "Gossip from " + folk[c.by].name; }
    switch c.k { "mark" | "unmark" => "A goo print", "stuff" | "trace" | "untrace" => "Something left behind", "storey" | "side" => "Where it was heard", "shut" => "A locked door", "whole" | "gone" => "A question of time", "seat" => "Somebody was seen", "note" => "A secret page", _ => "A little fact" }
}
fn clue_text(m, folk, c) {
    if c.t != () { return c.t; }
    if c.k == "never" { return fill_in(why_of(m, c.a)[1], #{ n: folk[c.g].name }); }
    let crime = crime_of(m.crime); let key = if c.k == "shut" && c.at != () { "shut_at" } else { c.k };
    let list = content("talk")[key]; let words = list[(c.room ?? 0) % list.len()];
    let map = #{ turn: crime.turn, Turn: capital(crime.turn), dust: crime.dust, thing: crime.thing, fine: crime.fine, Fine: capital(crime.fine), gone: crime.gone };
    if c.at != () { map.h = hours()[c.at]; map.H = capital(map.h); }
    if c.r != () { map.r = room_name(c.r); }
    if c.g != () { map.n = folk[c.g].name; }
    if c.k == "stuff" { map.a = content("stuff")[c.n][0]; }
    if c.k == "trace" { map.a = content("trace")[c.n][0]; }
    if c.k == "untrace" { let w = content("trace")[c.n]; map.a = w[1]; map.b = w[2]; }
    fill_in(words, map)
}
// What a clue means, in as few words as there can be
fn clue_so(m, folk, c) {
    switch c.k {
        "stuff" => { let two = content("stuff")[c.n][2]; "Only the " + room_name(two[0]) + " and the " + room_name(two[1]) + " have that." }
        "storey" => "It was done " + storey_name(c.n) + ".",
        "side" => "It was done " + side_name(c.n) + " of the manor.",
        "shut" => "Nobody was in the " + room_name(c.r) + if c.at == () { " all evening." } else { " at " + hours()[c.at] + "." },
        "mark" => "Whoever did it has " + content("marks")[c.n] + ".",
        "unmark" => "Whoever did it doesn't have " + content("marks")[c.n] + ".",
        "trace" => "Whoever did it wears " + content("trace")[c.n][1] + ".",
        "untrace" => "Whoever did it doesn't wear " + content("trace")[c.n][1] + ".",
        "whole" => "At " + hours()[c.at] + ", it hadn't been done yet.",
        "gone" => "By " + hours()[c.at] + ", it had been done already.",
        "seat" => folk[c.g].name + " was in the " + room_name(c.r) + " at " + hours()[c.at] + ".",
        "note" => "It was done " + reasons_of(m, c.of) + ".",
        "never" => "So " + folk[c.g].name + " didn't do it " + why_of(m, c.a)[0] + ".",
        _ => { let words = ""; for t in 0..3 { let r = c.where[t]; words += (if t > 0 { "  " } else { "" }) + capital(hours()[t]) + ": " + (if r < 0 { "won't say" } else { room_name(r) }) + "."; } words }
    }
}

/* ---- The case board ---- */

fn part_name(part) { switch part { "who" => "who", "where" => "where", "when" => "when", _ => "why" } }
fn true_one(part) { switch part { "who" => this.m.who, "where" => this.m.where, "when" => this.m.when, _ => this.m.why } }
fn found_all() { this.cards.len() == this.m.clues.len() + this.m.goos.len() }
fn card_now(id) { card_of(this.m, id, id.starts_with("g") && this.shown.contains(parse_int(id.sub_string(1)))) }
// A story that a clue in hand shows to be untrue, as [goo, card], or ()
fn misfit() {
    for g in this.asked { if this.m.goos[g].lie >= 0 && !this.shown.contains(g) { for id in this.cards { if id.starts_with("c") && clashes(this.m, this.card_now(id), g) { return [g, id]; } } } }
    ()
}
// Whether a card can still cross something out. A goo's own words wait until everything was found, since a fib may still come out.
fn has_use(id) {
    let c = this.card_now(id);
    if c.k == "says" && !this.shown.contains(c.g) && !this.found_all() { return false; }
    total(rule_out(this.m, c, this.marks)) < total(this.marks)
}
fn cross(part, i) {
    if part == "where" && !this.m.rooms.contains(i) { return; }
    let now = !this.marks[part][i]; this.marks[part][i] = now; sound(if now { "back" } else { "cross" });
}

/* ---- Hints: a nudge, then more, and the third does it ---- */

fn hint_now() {
    let m = this.m;
    if this.mode == "puzzle" { let k = m.locks[this.lock].kind; let next = puzzle_next(k, this.p); let h = content("puzzles")[k].hints; return #{ key: "p" + this.lock + next[0], one: h[0], two: fill_in(h[1], #{ a: next[1], b: next[2] }), what: "press", id: next[0] }; }
    for g in 0..m.goos.len() { if !this.asked.contains(g) && this.open.contains(m.goos[g].stand) { return #{ key: "g" + g, one: "There's somebody you haven't talked to yet.", two: "They're in the " + room_name(m.goos[g].stand) + ".", what: "go", id: "goo " + g }; } }
    for i in 0..m.clues.len() {
        let c = m.clues[i]; if this.has("c" + i) { continue; }
        if c.by != () { if this.asked.contains(c.by) { return #{ key: "c" + i, one: "Somebody knows more than they've said.", two: "Ask " + this.folk[c.by].name + " why anybody would do it.", what: "why", id: c.by }; } continue; }
        if this.open.contains(c.room) { let r = content("rooms")[c.room]; return #{ key: "c" + i, one: "There's still something to find " + storey_name(c.room / 3) + ".", two: "Have a look at " + r[4][c.slot][0] + " in the " + r[0] + ".", what: "go", id: "thing " + c.room + " " + c.slot }; }
    }
    for i in 0..m.locks.len() { if this.can_open(i) { let to = room_name(m.locks[i].to[0]); return #{ key: "l" + i, one: "Another room can be opened now.", two: "Try the padlock on the " + to + ".", what: "go", id: "lock " + i }; } }
    let odd = this.misfit();
    if odd != () { let c = this.card_now(odd[1]); let who = this.folk[odd[0]].name; return #{ key: "o" + odd[0], one: "Somebody's story doesn't fit with something you found.", two: "Show " + who + " this: " + clue_so(m, this.folk, c), what: "show", id: odd }; }
    for part in ["when", "where", "who", "why"] { let i = this.true_one(part); if !this.marks[part][i] { return #{ key: "x" + part, one: "Something on the case board was crossed out too soon.", two: "Look again at " + part_name(part) + ".", what: "uncross", id: [part, i] }; } }
    if !is_solved(this.marks) { for id in this.cards { if this.has_use(id) { let c = this.card_now(id); return #{ key: "u" + id + total(this.marks), one: "One of your clues can still cross something out.", two: "Think about this one. " + clue_so(m, this.folk, c), what: "use", id: id }; } } }
    #{ key: "end", one: "You have everything you need.", two: "Only one of each is left. Name them!", what: "name", id: 0 }
}
fn hint() {
    let h = this.hint_now(); let step = if this.hinted[0] == h.key { min(this.hinted[1] + 1, 2) } else { 0 };
    this.hinted = [h.key, step]; sound("tap");
    if step < 2 { this.tip = if step == 0 { h.one } else { h.two }; return; }
    this.hinted = ["", 0]; this.tip = "";
    switch h.what {
        "press" => { for id in h.id { this.press_puzzle(id); if this.mode != "puzzle" { break; } } }
        "go" => { this.mode = "house"; let r = if h.id.starts_with("goo") { this.m.goos[parse_int(h.id.sub_string(4))].stand } else if h.id.starts_with("lock") { this.m.locks[parse_int(h.id.sub_string(5))].to[0] } else { parse_int(h.id.split(" ")[1]) }; this.see(r); this.touch(h.id); }
        "why" => { this.who = h.id; this.mode = "ask"; this.ask_why(); }
        "show" => { this.who = h.id[0]; this.show_to(h.id[1]); }
        "uncross" => { this.mode = "board"; this.marks[h.id[0]][h.id[1]] = true; sound("back"); this.tip = "This one is still possible, so it's back."; }
        "use" => { this.mode = "board"; this.at = place_in(this.cards, h.id); this.marks = rule_out(this.m, this.card_now(h.id), this.marks); sound("cross"); this.tip = "So that's crossed out for you."; }
        "name" => { this.open_name(); this.pick = #{ who: only(this.marks.who), where: only(this.marks.where), why: only(this.marks.why) }; }
    }
}

/* ---- Naming who did it ---- */

fn open_name() { this.mode = "name"; this.pick = #{ who: only(this.marks.who), where: only(this.marks.where), why: only(this.marks.why) }; sound("tap"); }
fn accuse() {
    let p = this.pick; let m = this.m;
    if p.who < 0 || p.where < 0 || p.why < 0 { sound("no"); this.tip = "Pick who, where, and why first."; return; }
    let right = 0; if p.who == m.who { right += 1; } if p.where == m.where { right += 1; } if p.why == m.why { right += 1; }
    if right < 3 {
        this.stars = max(this.stars - 1, 1); this.tried += 1; sound("wrong"); shake(0.5); this.mode = "board";
        let words = ["none of that is right", "only one of those three is right", "two of those three are right"][right]; let list = content("talk").other;
        this.say_lines([[this.folk[p.who].id, this.cast_of(p.who).no], ["otto", fill_in(list[this.tried % list.len()], #{ right: words, Right: capital(words) })]]);
        return;
    }
    let key = "" + this.n; this.best[key] = max(this.best[key] ?? 0, this.stars); this.steps = [];
    for s in solve(m).steps { this.steps.push([s[0], told_apart(m, this.folk, s[1], s[2])]); }
    if this.n > 6 { let size = (this.n - 7) % 3; let k = (this.n - 7) / 3 + 1; if this.next[size] == k { this.next[size] = k + 1; } }
    let lines = [[this.folk[m.who].id, this.cast_of(m.who).guilty], [this.folk[m.who].id, "I did it in the " + room_name(m.where) + " at " + hours()[m.when] + ", " + why_of(m, m.why)[0] + "."], ["otto", crime_of(m.crime).end]];
    this.mode = "house"; this.after = "end"; this.see(m.where);
    this.say_lines(lines + (content("tale")["won " + this.n] ?? []));
}
// What was ruled out between two moments, in words
fn told_apart(m, folk, a, b) {
    let all = [];
    for g in 0..a.who.len() { if a.who[g] && !b.who[g] { all.push(folk[g].name); } }
    for r in 0..12 { if a.where[r] && !b.where[r] { all.push("the " + room_name(r)); } }
    for t in 0..3 { if a.when[t] && !b.when[t] { all.push(hours()[t] + " o'clock"); } }
    for w in 0..a.why.len() { if a.why[w] && !b.why[w] { all.push("\"" + why_of(m, w)[0] + "\""); } }
    if all.len() > 4 { let n = all.len() - 3; all = all.extract(0, 3); all.push("" + n + " more"); }
    let words = "Not "; for i in 0..all.len() { words += (if i == 0 { "" } else if i == all.len() - 1 { ", or " } else { ", " }) + all[i]; } words + "."
}
fn hush() { this.talk = []; this.said = 0; if this.after != "" { let what = this.after; this.after = ""; this.then_do(what); } }

/* ---- Pressing a puzzle's parts ---- */

fn press_puzzle(id) {
    let kind = this.m.locks[this.lock].kind; let p = this.p; let words = id.split(" "); let i = if words[1] == "up" || words[1] == "down" { 0 } else { parse_int(words[1]) };
    switch words[0] {
        "peg" => { p.now[i] = (p.now[i] + 1) % 4; sound("click"); }
        "bit" => { if p.sel < 0 { p.sel = i; sound("tap"); } else { let a = p.now[i]; p.now[i] = p.now[p.sel]; p.now[p.sel] = a; p.sel = -1; sound("click"); } }
        "key" => {
            sound("note" + i); p.last = i;
            if p.notes[p.done] == i { p.done += 1; } else { let n = p.notes.len() / 3; p.done = p.done / n * n; if p.notes[p.done] == i { p.done += 1; } }
        }
        "weight" => { p.on[i] = !p.on[i]; sound("click"); }
        "mirror" => { p.grid[i / p.n][i % p.n] = 3 - p.grid[i / p.n][i % p.n]; sound("click"); }
        "cord" => { let to = p.now + if words[1] == "up" { p.up } else { -p.down }; if to < 0 || to > 9 { sound("no"); this.tip = "The lift won't go that far."; return; } p.now = to; sound("creak"); }
        "face" => { p = woken(p, i); sound("voice" + i % 3); }
    }
    this.p = p; this.m.locks[this.lock].p = p;
    if puzzle_done(kind, p) { this.unlock(); }
}
fn unlock() {
    let to = this.m.locks[this.lock].to; let kind = this.m.locks[this.lock].kind;
    for r in to { if !this.open.contains(r) { this.open.push(r); this.glow["" + r] = 0.0; } }
    sound("solved"); sound("door"); burst(0.5, 0.7, "gold", 24); this.mode = "house"; this.lock = -1; this.p = (); this.tip = "";
    this.see(to[0]); this.walk(to[0], 0.0, 1.3, "");
    this.note_down(if kind == "eyes" { "A secret door swings open: the " } else { "It's open: the " } + room_name(to[0]) + if to.len() > 1 { ", and the " + room_name(to[1]) + "!" } else { "!" });
}

/* ---- What can be pressed ---- */

fn high() { 1.6 }
fn set_camera() {
    // `far` goes from one room to the whole manor, and `near` to somebody's face
    let f = this.far; let y = this.pv * 3.0; let z = 18.0 - this.pv * 5.0; let n = this.near;
    let x = this.px * (1.0 - f) + 8.0 * f; let cy = (y + 1.35) * (1.0 - f) + 5.7 * f; let cz = z * (1.0 - f) + 10.6 * f; let back = 10.6 * (1.0 - f) + 36.5 * f;
    if n > 0.0 && this.who >= 0 { let g = this.m.goos[this.who]; let s = this.stand_of(this.who); let e = n * n * (3.0 - 2.0 * n); x = x * (1.0 - e) + ((g.stand % 3) * 5.0 + 3.0 + s[0]) * e; cy = cy * (1.0 - e) + ((g.stand / 3) * 3.0 + 0.12) * e; cz = cz * (1.0 - e) + (18.0 - (g.stand / 3) * 5.0 + s[1]) * e; back = back * (1.0 - e) + 4.6 * e; }
    camera(x, cy + back * (0.44 - n * 0.2), cz + back * 0.9, x, cy, cz, 34);
}
fn place3(r, x, y, z) { on_screen((r % 3) * 5.0 + 3.0 + x, (r / 3) * 3.0 + y, 18.0 - (r / 3) * 5.0 + z) }
fn spot_at(id, at, w, h, label) { #{ id: id, x: limit(at.x - w / 2.0, 0.0, 1.0 - w), y: at.y - h / 2.0, w: w, h: h, label: label } }
fn in_view(at) { at != () && at.x > 0.02 && at.x < 0.98 && at.y > 0.2 && at.y < 1.4 }
fn tools() {
    let all = []; let list = [["map", if this.tfar > 0.5 { "Look closer" } else { "The whole manor" }], ["board", "Case board, " + this.cards.len() + " clues"], ["hint", "Hint"], ["menu", "All cases"]];
    for i in 0..4 { all.push(#{ id: list[i][0], x: [0.03, 0.225, 0.62, 0.815][i], y: 1.43, w: [0.16, 0.36, 0.16, 0.155][i], h: 0.14, label: list[i][1] }); }
    all
}
fn house_spots() {
    this.set_camera(); let all = [];
    if this.tfar > 0.5 {
        for r in 0..12 { let at = place3(r, 0.0, 1.1, 0.0); if at != () { all.push(spot_at("room " + r, at, 0.24, 0.2, room_name(r) + if this.open.contains(r) { ", open" } else if this.m.rooms.contains(r) { ", locked" } else { ", not in this mystery" })); } }
        return all + this.tools();
    }
    for i in 0..this.m.locks.len() { for r in this.m.locks[i].to { if !this.open.contains(r) { let at = place3(r, 0.0, 1.2, 0.0); if in_view(at) { all.push(spot_at("lock " + i + if r == this.m.locks[i].to[0] { "" } else { " too" }, at, 0.26, 0.24, "Padlock on the " + room_name(r))); } } } }
    let looks = content("rooms");
    for r in this.open { for s in 0..3 { let p = slot_place(s); let at = place3(r, p[0], p[1], p[2]); if in_view(at) { all.push(spot_at("thing " + r + " " + s, at, 0.15, 0.15, capital(looks[r][4][s][0]))); } } }
    for g in 0..this.m.goos.len() { let r = this.m.goos[g].stand; if this.open.contains(r) { let p = this.stand_of(g); let at = place3(r, p[0], 0.55, p[1]); if in_view(at) { all.push(spot_at("goo " + g, at, 0.17, 0.2, this.folk[g].name)); } } }
    all + this.tools()
}
fn bottom_two(a, a_says, b, b_says) { [#{ id: a, x: 0.05, y: 1.45, w: 0.43, h: 0.115, label: a_says }, #{ id: b, x: 0.52, y: 1.45, w: 0.43, h: 0.115, label: b_says }] }
fn peg_room(at, i) { let far = 1.0; for j in [i - 1, i + 1] { far = min(far, max(abs(at[i][0] - at[j][0]), abs(at[i][1] - at[j][1]))); } far }
fn puzzle_spots() {
    let k = this.m.locks[this.lock].kind; let p = this.p; let all = [];
    switch k {
        "gears" => { for i in 1..p.r.len() - 1 { let s = min(peg_room(p.at, i), 0.17); all.push(#{ id: "peg " + i, x: p.at[i][0] - s / 2.0, y: p.at[i][1] - s / 2.0, w: s, h: s, label: "Peg " + i + ": " + ["empty", "small wheel", "middle wheel", "large wheel"][p.now[i]] }); } }
        "picture" => { for i in 0..9 { all.push(#{ id: "bit " + i, x: 0.11 + (i % 3) * 0.26, y: 0.44 + (i / 3) * 0.26, w: 0.26, h: 0.26, label: "Row " + (i / 3 + 1) + ", number " + (i % 3 + 1) + if p.now[i] == i { ", home" } else { "" } }); } }
        "tune" => { for i in 0..6 { all.push(#{ id: "key " + i, x: 0.08 + i * 0.14, y: 0.98, w: 0.134, h: 0.36, label: ["Star", "Moon", "Drop", "Leaf", "Heart", "Sun"][i] }); } }
        "scales" => { let n = p.w.len(); let w = 0.86 / n; for i in 0..n { all.push(#{ id: "weight " + i, x: 0.07 + i * w, y: 1.12, w: w - 0.012, h: 0.2, label: "Weight of " + p.w[i] + if p.on[i] { ", on the scales" } else { "" } }); } }
        "light" => { let s = 0.78 / p.n; for r in 0..p.n { for c in 0..p.n { let g = p.grid[r][c]; if g == 1 || g == 2 { all.push(#{ id: "mirror " + (r * p.n + c), x: 0.13 + c * s, y: 0.44 + r * s, w: s, h: s, label: "Mirror in row " + (r + 1) + ", column " + (c + 1) }); } } } }
        "lift" => { all.push(#{ id: "cord up", x: 0.62, y: 0.52, w: 0.3, h: 0.34, label: "Up " + p.up + " floors" }); all.push(#{ id: "cord down", x: 0.62, y: 0.9, w: 0.3, h: 0.34, label: "Down " + p.down + if p.down == 1 { " floor" } else { " floors" } }); }
        _ => { for i in 0..9 { all.push(#{ id: "face " + i, x: 0.11 + (i % 3) * 0.265, y: 0.43 + (i / 3) * 0.275, w: 0.25, h: 0.262, label: if p.up[i] { "Awake" } else { "Asleep" } + " portrait, row " + (i / 3 + 1) + ", number " + (i % 3 + 1) }); } }
    }
    all + bottom_two("close", "Back", "hint", "Hint")
}
fn who_box(i) { let n = this.m.goos.len(); let w = 0.92 / n; #{ x: 0.04 + i * w, y: 0.12, w: w - 0.012, h: 0.24 } }
fn where_box(r) { #{ x: 0.04 + (r % 3) * 0.19, y: 0.665 - (r / 3) * 0.088, w: 0.184, h: 0.082 } }
fn when_box(t) { #{ x: 0.64, y: 0.4 + t * 0.118, w: 0.32, h: 0.11 } }
fn why_box(i) { let n = this.m.reasons.len(); let h = min(0.082, 0.3 / n); #{ x: 0.04, y: 0.775 + i * h, w: 0.92, h: h - 0.008 } }
fn board_spots(naming) {
    let all = [];
    let add = |id, b, label| #{ id: id, x: b.x, y: b.y, w: b.w, h: b.h, label: label };
    let says = |on| if naming { "" } else if on { ", possible" } else { ", crossed out" };
    for i in 0..this.m.goos.len() { all.push(add.call("who " + i, this.who_box(i), this.folk[i].name + says.call(this.marks.who[i]))); }
    for r in this.m.rooms { all.push(add.call("where " + r, where_box(r), room_name(r) + says.call(this.marks.where[r]))); }
    if !naming { for t in 0..3 { all.push(add.call("when " + t, when_box(t), capital(hours()[t]) + " o'clock" + says.call(this.marks.when[t]))); } }
    for i in 0..this.m.reasons.len() { all.push(add.call("why " + i, this.why_box(i), capital(why_of(this.m, i)[0]) + says.call(this.marks.why[i]))); }
    if naming { return all + bottom_two("close", "Not yet", "accuse", "They did it!"); }
    if this.cards.len() > 1 { all.push(#{ id: "before", x: 0.03, y: 1.14, w: 0.11, h: 0.2, label: "Clue before" }); all.push(#{ id: "after", x: 0.86, y: 1.14, w: 0.11, h: 0.2, label: "Next clue" }); }
    all.push(#{ id: "close", x: 0.03, y: 1.455, w: 0.17, h: 0.11, label: "Back" }); all.push(#{ id: "help", x: 0.215, y: 1.455, w: 0.2, h: 0.11, label: if this.help { "Stop helping me look" } else { "Help me look: mark clues that can still cross something out" } }); all.push(#{ id: "hint", x: 0.43, y: 1.455, w: 0.15, h: 0.11, label: "Hint" }); all.push(#{ id: "name", x: 0.595, y: 1.455, w: 0.375, h: 0.11, label: "Name who did it" });
    all
}
fn show_spots() {
    let list = this.paper_cards(); let all = []; let from = this.page * 4;
    for i in from..min(from + 4, list.len()) { all.push(#{ id: "give " + list[i], x: 0.05, y: 0.3 + (i - from) * 0.255, w: 0.9, h: 0.24, label: clue_so(this.m, this.folk, card_of(this.m, list[i], false)) }); }
    if list.len() > 4 { all.push(#{ id: "later", x: 0.52, y: 1.45, w: 0.43, h: 0.115, label: "More clues" }); }
    all.push(#{ id: "keep it", x: 0.05, y: 1.45, w: 0.43, h: 0.115, label: "Never mind" });
    all
}
fn open_case(n) { n == 1 || (this.best["" + (n - 1)] ?? 0) > 0 }
fn size_name(s) { ["Short", "Medium", "Long"][s] }
fn menu_spots() {
    let all = [];
    for i in 0..6 { if this.open_case(i + 1) { let s = this.best["" + (i + 1)] ?? 0; all.push(#{ id: "case " + (i + 1), x: 0.05 + (i % 2) * 0.455, y: 0.22 + (i / 2) * 0.225, w: 0.445, h: 0.21, label: "Case " + (i + 1) + ": " + crime_of(i).t + if s > 0 { ", " + s + " of 3 stars" } else { "" } }); } }
    if this.open_case(2) {
        for s in 0..3 { all.push(#{ id: "size " + s, x: 0.08 + s * 0.285, y: 1.045, w: 0.27, h: 0.105, label: size_name(s) + ", about " + [5, 10, 20][s] + " minutes" }); }
        all.push(#{ id: "less", x: 0.08, y: 1.175, w: 0.13, h: 0.12, label: "Number before" }); all.push(#{ id: "type", x: 0.225, y: 1.175, w: 0.36, h: 0.12, label: "Mystery number " + this.next[this.size] + ", type another" }); all.push(#{ id: "more", x: 0.6, y: 1.175, w: 0.13, h: 0.12, label: "Next number" });
        all.push(#{ id: "new", x: 0.745, y: 1.175, w: 0.175, h: 0.12, label: "Play this mystery" });
    }
    all.push(#{ id: "close", x: 0.2, y: 1.44, w: 0.6, h: 0.12, label: "Back to the manor" });
    all
}
fn type_spots() { let all = []; for i in 0..12 { let n = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "erase", "0", "done"][i]; all.push(#{ id: "digit " + n, x: 0.17 + (i % 3) * 0.225, y: 0.66 + (i / 3) * 0.16, w: 0.21, h: 0.145, label: capital(n) }); } all }
fn end_buttons() { let more = if this.n < 6 { "Next Case" } else { "New Mystery" }; [["on", more], ["how", "How?", "How it could be worked out"], ["menu", "Cases", "All cases"]] }

fn spots() {
    if this.talking() { return talk_spots(); }
    switch this.mode {
        "house" => this.house_spots(),
        "turn" => [#{ id: "close", x: 0.05, y: 1.45, w: 0.28, h: 0.115, label: "Put it back" }, #{ id: "spin left", x: 0.38, y: 1.45, w: 0.27, h: 0.115, label: "Turn it left" }, #{ id: "spin right", x: 0.68, y: 1.45, w: 0.27, h: 0.115, label: "Turn it right" }],
        "dust" => bottom_two("close", "Leave it", "puff", "Puff of powder"),
        "card" => [#{ id: "close", x: 0.14, y: 1.06, w: 0.72, h: 0.13, label: "Onto the case board" }],
        "puzzle" => this.puzzle_spots(),
        "ask" => [#{ id: "give", x: 0.05, y: 1.3, w: 0.9, h: 0.12, label: "Show a clue that doesn't fit" }, #{ id: "whys", x: 0.05, y: 1.44, w: 0.54, h: 0.12, label: "Why would anybody do it?" }, #{ id: "close", x: 0.61, y: 1.44, w: 0.34, h: 0.12, label: "Goodbye" }],
        "show" => this.show_spots(),
        "board" => this.board_spots(false),
        "name" => this.board_spots(true),
        "menu" => this.menu_spots(),
        "type" => type_spots(),
        "how" => { let all = []; if this.page > 0 { all.push(#{ id: "before", x: 0.05, y: 1.45, w: 0.28, h: 0.115, label: "Back" }); } all.push(#{ id: "close", x: 0.36, y: 1.45, w: 0.28, h: 0.115, label: "Close" }); if (this.page + 1) * 5 < this.steps.len() { all.push(#{ id: "after", x: 0.67, y: 1.45, w: 0.28, h: 0.115, label: "More" }); } all }
        _ => card_spots(this.end_buttons())
    }
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id != "hint" { this.tip = ""; }
    let words = id.split(" "); let what = words[0]; let mode = this.mode;
    if id == "hint" { this.hint(); return "keep"; }
    if mode == "house" {
        switch what {
            "map" => { this.tfar = if this.tfar > 0.5 { 0.0 } else { 1.0 }; sound("tap"); }
            "board" => { this.mode = "board"; sound("tap"); }
            "menu" => { this.mode = "menu"; sound("tap"); }
            "room" => { this.see(parse_int(words[1])); sound("tap"); }
            _ => { sound("tap"); this.touch(if words.len() > 2 && what == "lock" { "lock " + words[1] } else { id }); }
        }
        return "keep";
    }
    if mode == "puzzle" && id != "close" { this.press_puzzle(id); return "keep"; }
    if mode == "menu" || mode == "type" || mode == "end" { return this.menu_press(id, words); }
    switch what {
        "close" => { sound("tap"); if mode == "name" { this.mode = "board"; } else if mode == "how" { this.mode = "end"; this.page = 0; } else { this.mode = "house"; this.look = (); this.lock = -1; } }
        "spin" => { sound("turn"); this.turned(if words[1] == "left" { -45.0 } else { 45.0 }, 0.0); }
        "puff" => { let n = this.look.rubs; this.look.rubs = n + 1; let x = 0.14 + ((n % 4) * 3 + 1.5) * 0.06; let y = 0.44 + ((n / 4 % 4) * 3 + 1.5) * 0.06; burst(x, y, "paper", 8); this.rub(x, y); }
        "give" => { if words.len() > 1 { this.show_to(words[1]); } else if this.paper_cards().is_empty() { this.tip = "You haven't found anything to show yet."; sound("no"); } else { this.mode = "show"; this.page = 0; sound("tap"); } }
        "later" => { this.page = (this.page + 1) % ((this.paper_cards().len() + 3) / 4); sound("tap"); }
        "keep" => { this.mode = "ask"; sound("tap"); }
        "whys" => this.ask_why(),
        "before" => { sound("tap"); if mode == "how" { this.page -= 1; } else { this.at = (this.at + this.cards.len() - 1) % this.cards.len(); } }
        "after" => { sound("tap"); if mode == "how" { this.page += 1; } else { this.at = (this.at + 1) % this.cards.len(); } }
        "help" => { this.help = !this.help; sound("tap"); }
        "name" => this.open_name(),
        "accuse" => this.accuse(),
        "who" | "where" | "when" | "why" => { let i = parse_int(words[1]); if mode == "name" { this.pick[what] = i; sound("tap"); } else { this.cross(what, i); } }
        _ => return false
    }
    "keep"
}
fn menu_press(id, words) {
    let s = this.size;
    switch words[0] {
        "case" => { sound("door"); this.begin(parse_int(words[1])); return "fresh"; }
        "size" => { this.size = parse_int(words[1]); sound("tap"); }
        "less" => { this.next[s] = max(this.next[s] - 1, 1); sound("tap"); }
        "more" => { this.next[s] = min(this.next[s] + 1, 99999); sound("tap"); }
        "type" => { this.mode = "type"; this.typed = ""; sound("tap"); }
        "digit" => {
            sound("tap");
            if words[1] == "erase" { if this.typed == "" { this.mode = "menu"; } else { this.typed = this.typed.sub_string(0, this.typed.len() - 1); } }
            else if words[1] == "done" { if this.typed != "" && parse_int(this.typed) > 0 { this.next[s] = parse_int(this.typed); } this.mode = "menu"; }
            else if this.typed.len() < 5 { this.typed += words[1]; }
        }
        "new" => { sound("door"); this.begin(7 + (this.next[s] - 1) * 3 + s); return "fresh"; }
        "close" => { sound("tap"); this.mode = if this.best["" + this.n] != () && !this.steps.is_empty() { "end" } else { "house" }; }
        "how" => { sound("tap"); this.mode = "how"; this.page = 0; }
        "menu" => { sound("tap"); this.mode = "menu"; }
        "on" => { sound("door"); this.begin(if this.n < 6 { this.n + 1 } else { if this.n > 6 { this.size = (this.n - 7) % 3; } 7 + (this.next[this.size] - 1) * 3 + this.size }); return "fresh"; }
        _ => return false
    }
    "keep"
}

fn on_press(x, y) {
    if this.talking() { return false; }
    if this.mode == "house" || this.mode == "turn" { this.down = [x, y]; return true; }
    if this.mode == "dust" { this.down = [x, y]; this.rub(x, y); return true; }
    false
}
fn on_move(x, y) {
    if this.down == () || this.talking() { return false; }
    let dx = x - this.down[0]; let dy = y - this.down[1];
    if this.mode == "house" { let wide = 6.5 + this.far * 14.0; this.tx = limit(this.tx - dx * wide, 2.5, 13.5); this.tv = limit(this.tv + dy * wide / 5.0, -0.2, 3.1); this.px = this.tx; this.pv = this.tv; }
    else if this.mode == "turn" { this.turned(dx * 260.0, dy * 160.0); }
    else if this.mode == "dust" { this.rub(x, y); }
    else { return false; }
    // (Dusting may have found it, and then there's nothing left to rub)
    this.down = if this.mode == "card" { () } else { [x, y] }; true
}
fn on_release(x, y) { if this.down == () { return false; } this.down = (); true }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.mode == "turn" && key.starts_with("Arrow") { sound("turn"); switch key { "ArrowLeft" => this.turned(-30.0, 0.0), "ArrowRight" => this.turned(30.0, 0.0), "ArrowUp" => this.turned(0.0, -15.0), _ => this.turned(0.0, 15.0) } return true; }
    if key == "Backspace" || key == "Escape" {
        if this.mode == "house" { if this.tfar > 0.5 { this.tfar = 0.0; return true; } return false; }
        if this.mode == "end" { return false; }
        if this.mode == "type" { this.on_spot("digit erase"); return true; }
        this.on_spot(if this.mode == "show" { "keep it" } else { "close" }); return true;
    }
    if this.mode == "type" && key.len() == 1 && "0123456789".contains(key) { this.on_spot("digit " + key); return true; }
    if key == "h" && ["house", "puzzle", "board"].contains(this.mode) { this.on_spot("hint"); return true; }
    if key == "c" { if this.mode == "board" { this.on_spot("close"); return true; } if this.mode == "house" { this.on_spot("board"); return true; } }
    if this.mode == "house" {
        if key == "m" { this.on_spot("map"); return true; }
        let way = switch key { "a" => [-1.7, 0.0], "d" => [1.7, 0.0], "w" => [0.0, 0.5], "s" => [0.0, -0.5], _ => return false };
        this.tx = limit(this.tx + way[0], 2.5, 13.5); this.tv = limit(this.tv + way[1], -0.2, 3.1); return true;
    }
    false
}

fn finished() { false }
fn status() { "" }

/* ---- The demo ---- */

fn watch_start() { this.hush(); this.begin(7 + (200 + random(4000)) * 3 + random(2)); this.hush(); }
fn shows(id) { for s in this.spots() { if s.id == id { return true; } } false }
// What a hint would tell comes next, and here it's done by hand
fn next_press() {
    if this.me.hop < 1.0 || this.then != "" || abs(this.px - this.tx) + abs(this.pv - this.tv) + abs(this.far - this.tfar) > 0.02 { return (); }
    let mode = this.mode;
    if mode == "end" { if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return #{ act: ["spot", "how"], aim: 0.6, rest: 5.0 }; }
    if mode == "how" { return "next"; }
    if mode == "card" { return #{ act: ["spot", "close"], aim: 2.2, rest: 0.4 }; }
    if mode == "turn" { return if this.facing() > 0.72 { () } else { #{ act: ["pull", 0.3, 0.8, 0.66, 0.8], aim: 0.4, rest: 0.2 } }; }
    if mode == "dust" { return #{ act: ["pull", 0.2, 0.53, 0.8, 0.53, 0.8, 0.71, 0.2, 0.71, 0.2, 0.89, 0.8, 0.89, 0.8, 1.07, 0.2, 1.07], aim: 0.4, rest: 0.2 }; }
    if mode == "name" { return #{ act: ["spot", "accuse"], aim: 2.0, rest: 0.6 }; }
    let h = this.hint_now(); let what = h.what; let id = h.id;
    if mode == "puzzle" { if this.end_seen != this.lock { this.end_seen = this.lock; return ["wait", 1.6]; } return #{ act: ["spot", id[0]], aim: 0.5, rest: 0.4 }; }
    if mode == "show" { return #{ act: ["spot", if this.shows("give " + id[1]) { "give " + id[1] } else { "later" }], aim: 1.0, rest: 0.5 }; }
    if mode == "ask" { return #{ act: ["spot", if what == "why" && id == this.who { "whys" } else if what == "show" && id[0] == this.who { "give" } else { "close" }], aim: 0.8, rest: 0.5 }; }
    if mode == "board" {
        if what == "name" { return #{ act: ["spot", "name"], aim: 1.4, rest: 0.6 }; }
        if what == "uncross" { return ["spot", id[0] + " " + id[1]]; }
        if what != "use" { return #{ act: ["spot", "close"], aim: 0.8, rest: 0.4 }; }
        // The clue is read first, and then whatever it rules out is crossed out
        let at = place_in(this.cards, id);
        if this.at != at { this.at = at; return ["wait", 0.1]; }
        if this.end_seen != id + total(this.marks) && this.end_seen != id { this.end_seen = id; sound("tap"); return ["wait", 2.4]; }
        let left = rule_out(this.m, this.card_now(id), this.marks);
        for part in ["who", "where", "when", "why"] { for i in 0..left[part].len() {
            if left[part][i] || !this.marks[part][i] { continue; }
            // (Rooms that aren't in this mystery were never on the board)
            if !this.shows(part + " " + i) { this.marks[part][i] = false; continue; }
            return #{ act: ["spot", part + " " + i], aim: 0.45, rest: 0.15 };
        } }
        return ["wait", 0.1];
    }
    // In the house: over to where something is, by way of the whole manor when it's far
    if what == "use" || what == "name" || what == "uncross" { return #{ act: ["spot", "board"], aim: 0.8, rest: 0.6 }; }
    if what == "why" { id = "goo " + id; } else if what == "show" { id = "goo " + id[0]; }
    if this.shows(id) { return #{ act: ["spot", id], aim: 0.7, rest: 0.3 }; }
    let r = if id.starts_with("goo") { this.m.goos[parse_int(id.sub_string(4))].stand } else if id.starts_with("lock") { this.m.locks[parse_int(id.sub_string(5))].to[0] } else { parse_int(id.split(" ")[1]) };
    if this.tfar > 0.5 { return #{ act: ["spot", "room " + r], aim: 0.6, rest: 0.3 }; }
    #{ act: ["spot", "map"], aim: 0.5, rest: 0.4 }
}

/* ---- Movement ---- */

fn nearer(now, to, seconds, pace) { if abs(now - to) < 0.004 { to } else { now + (to - now) * min(seconds * pace, 1.0) } }
fn on_frame(seconds) {
    this.time += seconds;
    let busy = this.talk_frame(seconds) && this.quiet < 0.6;
    if this.px != this.tx || this.pv != this.tv || this.far != this.tfar { this.px = nearer(this.px, this.tx, seconds, 6.0); this.pv = nearer(this.pv, this.tv, seconds, 6.0); this.far = nearer(this.far, this.tfar, seconds, 5.0); busy = true; }
    let near = if this.mode == "ask" || this.mode == "show" { 1.0 } else { 0.0 };
    if this.near != near { this.near = nearer(this.near, near, seconds, 6.0); busy = true; }
    for r in this.glow.keys() { if this.glow[r] < 1.0 { this.glow[r] = min(this.glow[r] + seconds * 0.8, 1.0); busy = true; } }
    if this.note_time > 0.0 { this.note_time -= seconds; if this.note_time <= 0.0 { this.note = ""; } busy = true; }
    let me = this.me;
    if me.hop < 1.0 {
        busy = true; let was = me.hop; me.hop = min(me.hop + seconds * if me.room == me.to { 3.6 } else { 2.4 }, 1.0);
        if me.room == me.to { let part = min((me.hop - was) / max(1.0 - was, 0.01), 1.0); if abs(me.tox - me.x) + abs(me.toz - me.z) > 0.05 { me.turn = atan(me.tox - me.x, me.toz - me.z) * 57.3; } me.x += (me.tox - me.x) * part; me.z += (me.toz - me.z) * part; }
        else if me.hop >= 0.5 { me.room = me.to; me.x = me.tox; me.z = me.toz; me.turn = 0.0; me.hop = 0.5; me.up = true; sound("door"); }
        this.me = me;
        if me.hop >= 1.0 && this.then != "" { let what = this.then; this.then = ""; if this.mode == "house" { this.then_do(what); } }
    }
    if this.mode == "turn" { busy = true; if this.facing() > 0.72 { this.look.seen += seconds; if this.look.seen > 0.5 { this.found_it(); } } }
    if this.mode == "puzzle" && this.m.locks[this.lock].kind == "gears" { this.spin += seconds * 40.0; busy = true; }
    busy
}

/* ---- Building the manor. Every helper takes the middle of where a thing stands ---- */

fn dark_of(c) { mix(c, "#000000", 0.3) }
fn lamp_on(x, y, z, c) { stand_can(x, y, z, 0.2, 0.06, 0.8, "#caa04a"); put_rod(x, y + 0.2, z, 0.05, 0.36, "#caa04a", 0, 0); stand_can(x, y + 0.34, z, 0.42, 0.3, 0.6, c, "glow"); }
fn candle(x, y, z) { stand_can(x, y, z, 0.1, 0.22, 0.9, "#fff3dc"); stand_egg(x, y + 0.22, z, 0.08, 0.15, 0.08, "#ffc24a", "glow"); }
fn framed(x, y, w, h, c) { stand_box(x, y, -2.12, w, h, 0.12, "#e0a93a"); stand_box(x, y + 0.08, -2.06, w - 0.16, h - 0.16, 0.08, c); }
fn window(x, y, w, h) { stand_box(x, y, -2.2, w + 0.2, h + 0.2, 0.12, "#e9ddff"); stand_box(x, y + 0.1, -2.14, w, h, 0.1, "#9db8ff", "glow"); stand_box(x, y + 0.1, -2.07, 0.07, h, 0.06, "#e9ddff"); stand_box(x, y + 0.1 + h * 0.5, -2.07, w, 0.07, 0.06, "#e9ddff"); }
fn wheel3(x, y, z, s, c) { solid_can(#{ x: x, y: y, z: z, w: s, h: 0.12, round: 0.02, color: c, tilt: 90 }); for i in 0..5 { solid_block(#{ x: x, y: y, z: z, w: s * 1.18, h: s * 0.16, d: 0.12, round: 0.02, color: c, roll: i * 36 }); } solid_can(#{ x: x, y: y, z: z + 0.05, w: s * 0.3, h: 0.14, color: dark_of(c), tilt: 90 }); }
fn plant(x, y, z, s, c) { stand_can(x, y, z, s * 0.5, s * 0.4, 1.2, "#d0694f"); for i in 0..5 { solid_stalk(#{ x: x, y: y + s * 0.35, z: z, w: s * 0.2, d: s * 0.06, h: s * (0.8 + luck(i) * 0.4), top: 0.2, lean_x: (i - 2) * s * 0.24, lean_z: (i % 3 - 1) * s * 0.2, color: c, sway: 0.03 }); } }

// Each room has a thing on its left, one on its right, and one on its wall, with room on top of the first two
fn furnish(r) {
    switch r {
        0 => {
            for i in 0..3 { let x = [-1.75, -1.05, -1.4][i]; let y = [0.0, 0.0, 0.0][i]; stand_can(x, y, -1.5 + [0.0, 0.0, 0.62][i], 0.66, 0.86, 1.0, ["#8a4a63", "#7a4258", "#94506b"][i], "wood"); for k in 0..2 { stand_can(x, y + 0.15 + k * 0.45, -1.5 + [0.0, 0.0, 0.62][i], 0.72, 0.07, 1.0, "#c9a24e"); } }
            stand_box(1.45, 0, -1.4, 1.3, 0.8, 0.9, "#6d5c96", "wood"); for i in 0..4 { let c = ["#d23c5e", "#8a4bd0", "#e8892f", "#3f9e6a"][i]; stand_can(1.0 + i * 0.3, 0.8, -1.6, 0.24, 0.32, 1.0, c, "jelly"); stand_can(1.0 + i * 0.3, 1.12, -1.6, 0.26, 0.06, 0.9, "#f4e4c0"); }
            for k in 0..2 { stand_box(0.0, 1.25 + k * 0.7, -2.0, 1.7, 0.09, 0.4, "#8d78c4"); for i in 0..5 { stand_can(-0.64 + i * 0.32, 1.34 + k * 0.7, -2.0, 0.22, 0.3, 1.0, ["#d23c5e", "#ffb43a", "#8a4bd0", "#e8892f", "#3f9e6a"][(i + k * 2) % 5], "jelly"); } }
        }
        1 => {
            stand_box(-1.5, 0, -1.4, 1.3, 0.8, 1.0, "#39465c"); for i in 0..9 { stand_egg(-1.95 + (i % 5) * 0.23, 0.68, -1.6 + (i / 5) * 0.3, 0.3, 0.26, 0.3, "#23222e", "rock"); }
            stand_can(1.35, 0, -1.4, 1.35, 1.0, 1.0, "#b8574a"); stand_egg(1.35, 0.55, -1.4, 1.35, 1.1, 1.35, "#c9634f"); stand_can(1.35, 1.55, -1.4, 0.36, 1.3, 1.0, "#c89a4a"); stand_egg(1.35, 0.25, -0.76, 0.55, 0.45, 0.2, "#ffb03a", "glow"); for i in 0..3 { put_rod(1.17 + i * 0.18, 0.47, -0.64, 0.05, 0.5, "#39465c", 0, 0); }
            for k in 0..3 { put_rod(-0.2, 1.3 + k * 0.45, -2.0, 0.17, 2.7, ["#c89a4a", "#8fa7bd", "#b8574a"][k], 0, 90); } put_rod(-0.9, 1.7, -1.95, 0.17, 1.5, "#c89a4a", 0, 0); wheel3(0.1, 1.75, -1.85, 0.42, "#e0574a");
        }
        2 => {
            stand_box(-1.45, 0, -1.35, 1.15, 0.6, 0.8, "#a5443f"); solid_can(#{ x: -1.45, y: 0.62, z: -1.35, w: 0.8, h: 1.15, color: "#b8504a", roll: 90 }); for i in -1..2 { stand_box(-1.45 + i * 0.45, 0, -1.35, 0.1, 1.03, 0.86, "#ffc83d"); }
            stand_can(1.45, 0, -1.4, 0.95, 0.75, 0.9, "#d8c8f0", "rock"); stand_egg(1.45, 0.75, -1.4, 0.7, 0.5, 0.5, "#ffc83d"); stand_egg(1.75, 1.05, -1.35, 0.26, 0.4, 0.26, "#ffc83d"); stand_can(1.95, 1.32, -1.3, 0.1, 0.12, 0.2, "#ff8a3a");
            for i in 0..3 { stand_can(-0.45 + i * 0.4, 0, -1.7 + (i % 2) * 0.35, 0.42, 0.2 + i * 0.13, 1.0, "#ffc83d"); }
            solid_can(#{ x: 0, y: 1.6, z: -2.05, w: 1.5, h: 0.24, color: "#8f86b8", tilt: 90 }); solid_can(#{ x: 0, y: 1.6, z: -1.95, w: 1.15, h: 0.2, color: "#b6add8", tilt: 90 }); for i in 0..3 { solid_block(#{ x: 0, y: 1.6, z: -1.82, w: 0.95, h: 0.09, d: 0.09, color: "#ffc83d", roll: i * 60 }); }
        }
        3 => {
            stand_box(-1.45, 0, -1.4, 1.2, 0.95, 1.0, "#e8e2f4"); stand_box(-1.45, 0.2, -0.88, 0.8, 0.5, 0.06, "#ff9a3a", "glow"); stand_box(-1.45, 0.95, -1.4, 1.26, 0.06, 1.06, "#39465c"); stand_can(-1.75, 1.0, -1.6, 0.42, 0.28, 1.05, "#d2574e"); stand_box(-1.45, 1.9, -1.7, 1.2, 0.5, 0.8, "#5aa6a8"); 
            stand_box(1.35, 0.78, -1.3, 1.5, 0.12, 1.0, "#f3efff"); for i in 0..4 { stand_box(1.35 + [-0.62, 0.62][i % 2], 0, -1.3 + [-0.38, 0.38][i / 2], 0.12, 0.8, 0.12, "#5aa6a8"); } stand_egg(1.75, 0.9, -1.5, 0.4, 0.26, 0.4, "#f0d2a0"); stand_can(0.95, 0.9, -1.5, 0.3, 0.2, 1.3, "#7fd0e0");
            stand_box(0.0, 1.95, -2.0, 1.4, 0.08, 0.3, "#bfe8dc"); for i in 0..4 { let x = -0.52 + i * 0.35; let s = 0.24 + (i % 3) * 0.05; put_rod(x, 1.82, -1.92, 0.03, 0.28, "#39465c", 0, 0); solid_can(#{ x: x, y: 1.6 - s * 0.3, z: -1.92, w: s, h: 0.08, color: ["#d2574e", "#e0a93a", "#7f8fb0", "#c8743f"][i], tilt: 90 }); }
        }
        4 => {
            stand_box(-1.45, 0.72, -1.4, 1.2, 0.12, 0.8, "#b0563f", "wood"); for i in 0..2 { stand_can(-1.45 + [-0.42, 0.42][i], 0, -1.4, 0.18, 0.74, 0.7, "#b0563f", "wood"); } lamp_on(-1.85, 0.84, -1.5, "#ffc46a");
            stand_can(1.5, 0, -1.4, 0.6, 0.8, 1.25, "#3f8f92"); for i in 0..4 { put_rod(1.38 + i * 0.09, 0.95, -1.4, 0.06, 0.9, ["#d2574e", "#e0a93a", "#6a5bd0", "#ff8fb8"][i], 0, (i - 1) * 9); }
            // (Its fire burns whatever else is dark)
            stand_box(0.0, 0, -1.95, 1.7, 1.5, 0.5, "#e6dcf6", "stone"); stand_box(0.0, 0.05, -1.72, 1.0, 0.95, 0.2, "#33203a"); for i in 0..3 { stand_can(-0.26 + i * 0.26, 0.12, -1.6, 0.32, 0.44 + (i % 2) * 0.26, 0.02, ["#ff8a2a", "#ffc83d", "#ff6a2a"][i], "glow"); } stand_box(0, 1.5, -1.9, 1.95, 0.14, 0.66, "#f4ecff");
            stand_box(0, 0.005, 0.7, 2.6, 0.03, 2.2, "#c8405f"); stand_box(0, 0.01, 0.7, 2.2, 0.035, 1.8, "#e0607a");
        }
        5 => {
            stand_box(-1.45, 0.72, -1.4, 1.3, 0.1, 0.8, "#c8e8d0"); for i in 0..2 { stand_box(-1.45 + [-0.55, 0.55][i], 0, -1.4, 0.1, 0.74, 0.7, "#8fc8a8"); } for i in 0..3 { plant(-1.85 + i * 0.4, 0.82, -1.5, 0.4, ["#5fc06a", "#8fd160", "#3fae7a"][i]); }
            stand_can(1.45, 0, -1.3, 0.95, 0.4, 1.1, "#d0694f"); for i in 0..7 { let a = i * 0.9; stand_egg(1.45 + sin(a) * 0.36, 0.42, -1.3 + cos(a) * 0.3, 0.6, 0.55, 0.5, if i % 2 == 0 { "#7fd070" } else { "#a4e08a" }); } stand_egg(1.45, 0.5, -1.3, 0.7, 0.6, 0.7, "#c2f0a2");
            for i in 0..3 { window([-1.6, 0.0, 1.6][i], 1.15, 1.1, 1.2); } for i in 0..7 { stand_egg(-0.75 + i * 0.25, 1.15 + luck(i) * 1.1, -1.98, 0.34, 0.22, 0.14, if i % 2 == 0 { "#4fae5a" } else { "#6fc86a" }); }
            plant(2.0, 0, 0.4, 0.9, "#3fae7a"); plant(-2.0, 0, 0.1, 0.8, "#8fd160");
        }
        6 => {
            stand_box(-1.45, 0.72, -1.4, 1.25, 0.12, 0.85, "#8a4f3f", "wood"); for i in 0..2 { stand_box(-1.45 + [-0.48, 0.48][i], 0, -1.4, 0.22, 0.74, 0.75, "#8a4f3f", "wood"); } lamp_on(-1.85, 0.84, -1.6, "#6fe0b0");
            stand_can(1.45, 0, -1.4, 0.6, 0.12, 0.8, "#b0563f"); put_rod(1.45, 0.35, -1.4, 0.1, 0.6, "#e0a93a", 0, 0); solid_ball(#{ x: 1.45, y: 0.95, z: -1.4, size: 0.72, color: "#4fa3e8" }); stand_egg(1.35, 0.92, -1.12, 0.4, 0.26, 0.2, "#6fc86a"); put_rod(1.45, 0.95, -1.4, 0.05, 1.0, "#e0a93a", 0, 22);
            stand_box(0, 0, -2.0, 1.75, 2.5, 0.16, "#5a3548"); for k in 0..5 { stand_box(0, 0.05 + k * 0.58, -1.9, 1.8, 0.07, 0.4, "#7a4658"); } for i in 0..2 { stand_box([-0.9, 0.9][i], 0, -1.9, 0.09, 2.5, 0.42, "#7a4658"); }
            for k in 0..4 { let x = -0.8; for i in 0..11 { let w = 0.1 + luck(k * 13 + i) * 0.06; let h = 0.32 + luck(k * 7 + i * 3) * 0.14; stand_box(x + w / 2.0, 0.12 + k * 0.58, -1.86, w, h, 0.26, ["#d8574e", "#4f8fd6", "#e2b13c", "#5bb381", "#9a6fd0", "#e58a4a"][(k + i * 5) % 6]); x += w + 0.012; if x > 0.72 { break; } } }
        }
        7 => {
            // The piano
            stand_box(-1.4, 0, -1.55, 1.35, 1.0, 0.6, "#3a2a5a"); stand_box(-1.4, 0.55, -1.15, 1.35, 0.12, 0.45, "#3a2a5a"); stand_box(-1.4, 0.66, -1.12, 1.2, 0.05, 0.32, "#ffffff"); for i in 0..8 { stand_box(-1.9 + i * 0.145, 0.7, -1.18, 0.06, 0.05, 0.18, "#1c1430"); } stand_box(-1.4, 1.0, -1.55, 1.45, 0.07, 0.7, "#58407f"); candle(-1.9, 1.07, -1.5);
            stand_can(1.4, 0.1, -1.35, 1.05, 0.72, 1.0, "#d2405f"); stand_can(1.4, 0.8, -1.35, 1.1, 0.08, 1.0, "#ffc83d"); stand_can(1.4, 0.86, -1.35, 0.98, 0.04, 1.0, "#fff3e0"); stand_can(1.4, 0.06, -1.35, 1.1, 0.08, 1.0, "#ffc83d");
            framed(0.0, 1.1, 1.3, 1.0, "#fff8ea"); for k in 0..3 { stand_box(0, 1.36 + k * 0.2, -2.0, 1.0, 0.02, 0.02, "#3a2a5a"); } for i in 0..5 { stand_egg(-0.4 + i * 0.2, 1.33 + [0.0, 0.2, 0.1, 0.4, 0.2][i], -1.99, 0.12, 0.1, 0.05, "#3a2a5a"); }
            for i in 0..3 { solid_can(#{ x: 1.95, y: 1.4 + i * 0.1, z: -1.6 - i * 0.1, w: 0.2 + i * 0.25, h: 0.2, color: "#ffc83d", tilt: 60 }); }
        }
        8 => {
            stand_box(-1.45, 0.5, -1.3, 1.2, 0.2, 0.7, "#e6dcf6", "rock"); for i in 0..2 { stand_box(-1.45 + [-0.4, 0.4][i], 0, -1.3, 0.26, 0.5, 0.6, "#cdbfe6", "rock"); }
            stand_can(1.5, 0, -1.4, 0.7, 0.7, 0.9, "#cdbfe6", "rock"); stand_egg(1.5, 0.66, -1.4, 0.62, 0.62, 0.6, "#efe8fb"); stand_egg(1.37, 0.98, -1.14, 0.09, 0.12, 0.08, "#8f80b0"); stand_egg(1.63, 0.98, -1.14, 0.09, 0.12, 0.08, "#8f80b0");
        }
        9 => {
            stand_box(-1.45, 0, -1.4, 1.2, 0.62, 0.8, "#a86a4a", "wood"); solid_can(#{ x: -1.45, y: 0.62, z: -1.4, w: 0.78, h: 1.2, color: "#b8744f", roll: 90 }); for i in 0..2 { stand_box(-1.45 + [-0.38, 0.38][i], 0, -1.4, 0.12, 1.03, 0.84, "#e0a93a"); }
            // The rocking horse
            for i in 0..2 { solid_block(#{ x: 1.45, y: 0.1, z: -1.4 + [-0.2, 0.2][i], w: 1.2, h: 0.09, d: 0.08, round: 0.04, color: "#d2405f" }); } for i in 0..4 { put_rod(1.45 + [-0.3, 0.3][i % 2], 0.35, -1.4 + [-0.17, 0.17][i / 2], 0.1, 0.5, "#f3efff", 0, 0); } stand_egg(1.45, 0.5, -1.4, 0.95, 0.42, 0.42, "#f3efff"); stand_egg(1.92, 0.78, -1.4, 0.34, 0.46, 0.26, "#f3efff"); stand_egg(1.05, 0.62, -1.4, 0.2, 0.42, 0.16, "#ff8fb8"); stand_egg(1.8, 1.05, -1.4, 0.16, 0.3, 0.2, "#ff8fb8"); stand_box(1.4, 0.88, -1.4, 0.34, 0.08, 0.4, "#6a5bd0");
            for i in 0..5 { put_rod(-0.02, 1.7, -2.05, 0.02, 1.5, "#e9ddff", 0, i * 36); } for i in 0..3 { for k in 0..8 { let a = k * 0.785; let s = 0.24 + i * 0.2; solid_block(#{ x: cos(a) * s, y: 1.7 + sin(a) * s, z: -2.05, w: 0.02, h: s * 0.8, d: 0.02, color: "#e9ddff", roll: -a * 57.3 }); } }
            for i in 0..3 { stand_box(-0.35 + i * 0.4, i * 0.0, -1.5 + (i % 2) * 0.3, 0.42, 0.34 + i * 0.12, 0.4, ["#6a5bd0", "#3f8f92", "#c8743f"][i]); }
        }
        10 => {
            stand_box(-1.45, 0, -1.4, 1.1, 0.75, 0.8, "#5a4a8c", "wood"); for i in 0..5 { wheel3(-1.85 + (i % 3) * 0.4, 0.85 + (i / 3) * 0.14, -1.5 + i * 0.1, 0.32, ["#e0a93a", "#b8c4e0", "#e07a4a"][i % 3]); }
            stand_can(1.45, 0.42, -1.4, 0.95, 0.72, 0.5, "#e0a93a"); stand_egg(1.45, 0.3, -1.4, 0.24, 0.24, 0.24, "#b07a2a"); for i in 0..2 { stand_box(1.45 + [-0.6, 0.6][i], 0, -1.4, 0.12, 1.5, 0.14, "#5a4a8c"); } stand_box(1.45, 1.42, -1.4, 1.4, 0.14, 0.18, "#5a4a8c");
            solid_can(#{ x: 0, y: 1.6, z: -2.1, w: 1.75, h: 0.14, color: "#e0a93a", tilt: 90 }); solid_can(#{ x: 0, y: 1.6, z: -2.04, w: 1.55, h: 0.14, color: "#ffe9b0", tilt: 90, look: "glow" }); for i in 0..12 { let a = i * 0.5236; stand_box(sin(a) * 0.64, 1.56 + cos(a) * 0.64, -1.95, 0.07, 0.09, 0.04, "#3a2a5a"); } solid_block(#{ x: 0.1, y: 1.78, z: -1.94, w: 0.07, h: 0.44, d: 0.04, color: "#3a2a5a", roll: 30 }); solid_block(#{ x: -0.13, y: 1.5, z: -1.94, w: 0.06, h: 0.4, d: 0.04, color: "#3a2a5a", roll: 55 });
        }
        _ => {
            stand_box(-1.45, 0, -1.45, 1.3, 0.75, 0.6, "#5a6ac0"); stand_box(-1.45, 0.75, -1.4, 1.35, 0.1, 0.75, "#cfe0ff", "plain", 0, 18, 0); for i in 0..5 { stand_egg(-1.9 + i * 0.22, 0.92 - (i % 2) * 0.05, -1.35 + (i % 3) * 0.1, 0.07, 0.05, 0.07, "#ffc83d", "glow"); }
            stand_can(1.45, 0, -1.3, 0.7, 0.1, 0.9, "#39465c"); put_rod(1.45, 0.45, -1.3, 0.12, 0.8, "#8fa7bd", 0, 0); solid_can(#{ x: 1.45, y: 1.05, z: -1.4, w: 0.4, h: 1.2, top: 0.7, color: "#e0a93a", tilt: 40, roll: 24 });
            for i in 0..3 { window([-1.6, 0.0, 1.6][i], 1.1, 1.2, 1.35); }
            for i in 0..4 { solid_star(#{ x: -1.5 + i, y: 2.5, z: -1.95, w: 0.22, h: 0.22, d: 0.08, color: "#ffe58a", look: "glow" }); }
        }
    }
}
fn build_room(r) {
    let how = content("rooms")[r]; let wall = how[1]; let trim = how[2]; let floor = how[3];
    // The floor in two shades, the wall behind with a rail and stripes, and the wall on the left with its doorway
    stand_box(0, -0.42, 0, 5.0, 0.42, 5.1, dark_of(floor)); for i in 0..5 { stand_box(-2.0 + i, -0.02, 0.15, 0.96, 0.05, 4.66, if i % 2 == 0 { floor } else { mix(floor, "#ffffff", 0.1) }, if r < 3 || r == 5 { "stone" } else { "plain" }); }
    stand_box(0, -0.4, -2.45, 5.0, 3.1, 0.4, wall, if r < 3 { "stone" } else { "plain" });
    if r > 2 { for i in 0..8 { stand_box(-2.1 + i * 0.6, 0.9, -2.26, 0.26, 1.75, 0.04, mix(wall, "#ffffff", 0.1)); } }
    stand_box(0, 0, -2.22, 4.7, 0.85, 0.08, mix(wall, "#000000", 0.22)); stand_box(0, 0.84, -2.2, 4.7, 0.08, 0.13, trim); stand_box(0, 0, -2.18, 4.7, 0.14, 0.12, trim); stand_box(0, 2.56, -2.2, 5.0, 0.16, 0.2, trim);
    stand_box(-2.5, -0.4, -1.3, 0.34, 3.1, 2.2, dark_of(wall)); stand_box(-2.5, 1.65, 0.45, 0.34, 1.05, 1.4, dark_of(wall)); stand_box(-2.5, -0.4, 1.8, 0.34, 3.1, 1.3, dark_of(wall)); stand_box(-2.5, 2.7, 0, 0.44, 0.12, 5.0, trim);
    furnish(r);
}
fn build_manor() {
    // The hill it's built into, its corner towers, its roof, and the garden in front
    for k in 0..4 { let z = 18.0 - k * 5.0; let y = k * 3.0; for s in 0..2 { let x = [-25.7, 41.7][s]; stand_box(x, y - 6.4, z - 0.6, 50.0, 6.0 + if k == 0 { 0.0 } else { -0.4 }, 6.4, ["#3f7a62", "#3a7060", "#35665c", "#305c58"][k], "grass"); } }
    for s in 0..2 { let x = [-0.35, 16.0][s]; for k in 0..4 { let z = 15.7 - k * 5.0; let y = k * 3.0; stand_can(x, y - 0.6, z, 1.5, 4.0, 1.0, "#8577b8", "stone"); stand_can(x, y + 3.3, z, 1.8, 0.3, 1.0, "#c9b8ee"); stand_can(x, y + 3.6, z, 1.9, 1.7, 0.02, ["#7a3f8f", "#93406f"][(k + s) % 2]); stand_egg(x, y + 5.2, z, 0.2, 0.2, 0.2, "#ffc83d"); stand_box(x, y + 1.3, z + 0.74, 0.4, 0.8, 0.12, "#ffcf7a", "glow"); } }
    stand_box(15.5, -0.4, 18, 0.34, 3.1, 5.0, "#5a4a8c"); for k in 1..4 { stand_box(15.5, k * 3.0 - 0.4, 18 - k * 5.0, 0.34, 3.1, 5.0, "#5a4a8c"); }
    for i in 0..5 { let x = 1.6 + i * 3.2; let h = [2.2, 3.0, 4.2, 3.0, 2.2][i]; solid_can(#{ x: x, y: 11.6 + h / 2.0, z: -1.2, w: 4.4, h: h, top: 0.02, color: if i % 2 == 0 { "#7a3f8f" } else { "#693680" } }); stand_egg(x, 11.5 + h, -1.2, 0.24, 0.24, 0.24, "#ffc83d"); }
    for i in 0..2 { let x = [4.7, 11.4][i]; stand_box(x, 12.0, -0.9, 0.7, 2.9, 0.7, "#9a5a6a", "stone"); stand_box(x, 14.8, -0.9, 0.9, 0.2, 0.9, "#c9b8ee"); }
    stand_box(8, -1.0, 24.4, 60, 0.6, 8.0, "#3f7a62", "grass"); stand_box(8, -0.6, 21.0, 15.4, 0.22, 0.9, "#8577b8", "stone");
    for i in 0..7 { stand_box(8.0 + (i % 2) * 0.3 - 0.15, -0.42, 21.8 + i * 0.8, 1.3, 0.06, 0.6, "#a89ad0", "rock"); }
    for i in 0..12 { let x = -2.0 + i * 1.82; if abs(x - 8.0) < 1.6 { continue; } stand_egg(x, -0.6, 22.3, 1.5, 0.95, 0.9, if i % 2 == 0 { "#357055" } else { "#2f654e" }, "grass"); }
    for i in 0..2 { let x = [6.3, 9.7][i]; stand_can(x, -0.5, 22.2, 0.5, 1.5, 0.7, "#8577b8", "stone"); stand_egg(x, 1.0, 22.2, 0.5, 0.5, 0.5, "#ffd27a", "glow"); }
    for i in 0..14 { let left = i % 2 == 0; let k = i / 2 % 4; let x = if left { -3.0 - luck(i) * 5.0 } else { 19.0 + luck(i) * 5.0 }; solid_tree(#{ x: x, y: k * 3.0 - 0.5, z: 17.6 - k * 5.0 - luck(i + 5) * 2.0, w: 2.2, h: 3.0 + luck(i + 9) * 1.6, color: ["#2f6a5a", "#3f6f8a", "#5a4f8f"][i % 3], trunk: "#4a3a5a", seed: i, kind: if i % 3 == 0 { "pine" } else { "leafy" } }); }
}
// Whether a room can be anywhere on the screen, so that nothing is drawn outside it
fn seen_in(r) { this.far > 0.02 || this.near > 0.02 || abs(r / 3 - this.pv) < 1.9 }
fn draw_portraits(me_x, me_y) {
    // They look at our goo, wherever it goes
    for i in 0..4 {
        let r = [8, 8, 8, 4][i]; if !this.seen_in(r) { continue; } let x = (r % 3) * 5.0 + 3.0 + [-0.8, 0.0, 0.8, 0.0][i]; let y = (r / 3) * 3.0 + [1.72, 1.85, 1.72, 2.12][i]; let z = 18.0 - (r / 3) * 5.0 - 2.0; let s = if i == 3 { 0.62 } else { 0.85 };
        let c = ["#e2574c", "#4fa3e8", "#7ddc9a", "#b06ad8"][i];
        solid_goo(#{ name: "portrait " + i, x: x, y: y - 0.26 * s, z: z + 0.02, w: 0.52 * s, h: 0.56 * s, color: c, clear: 0, loose: 0.3, eyes: ["slits", "round", "one", "one"][i], look_x: limit((me_x - x) * 0.3, -1.0, 1.0), look_y: limit((y - me_y) * 0.25, -1.0, 1.0), wears: [["top_hat"], ["bow"], ["crown"], ["flowers"]][i] });
    }
}
fn draw_house() {
    for r in 0..12 { if model("room " + r) { build_room(r); if r == 8 { for i in 0..3 { let x = [-0.8, 0.0, 0.8][i]; let y = [1.35, 1.48, 1.35][i]; stand_box(x, y, -2.14, 0.74, 0.86, 0.12, "#e0a93a"); stand_box(x, y + 0.08, -2.07, 0.58, 0.7, 0.06, ["#3f5a93", "#8c3f5f", "#5a4a8c"][i]); } } if r == 4 { stand_box(0.0, 1.76, -2.16, 0.62, 0.78, 0.12, "#e0a93a"); stand_box(0.0, 1.83, -2.09, 0.48, 0.64, 0.06, "#3f5a73"); } end_model(); } }
    if model("manor") { build_manor(); end_model(); }
    this.set_camera();
    sky("#1b1448", "#5a4596"); sunlight(-0.45, 0.75, 0.6, 0.62);
    let rows = []; for z in 0..21 { rows.push(if z % 5 == 0 { "1111111111111111" } else if z % 5 == 3 { "1....,....,....1" } else { "1....1....1....1" }); }
    let lamps = [[6.3, 22.6, 4.0, "#ffcf7a"], [9.7, 22.6, 4.0, "#ffcf7a"]];
    let warm = ["#ffb0a0", "#ff9a50", "#ffd060", "#ffe0a8", "#ffb868", "#b8ffd8", "#c8ffb8", "#ffb8e8", "#ffc890", "#ffc070", "#ffe090", "#a8c8ff"];
    for r in 0..12 {
        let x = (r % 3) * 5.0 + 3.0; let z = 18.0 - (r / 3) * 5.0;
        if this.open.contains(r) { let g = this.glow["" + r] ?? 1.0; lamps.push([x - 1.2, z - 0.4, 0.4 + 4.2 * g, warm[r]]); lamps.push([x + 1.3, z + 0.4, 0.4 + 4.0 * g, warm[r]]); }
        else if this.m.rooms.contains(r) { lamps.push([x, z + 0.8, 2.6, "#7f74d8"]); }
    }
    dark(#{ color: "#5b57a0", much: 0.92, wet: 0.25, rows: rows, lamps: lamps, x: 8, z: 11, wide: 28, deep: 28 });
    solid_model("manor", #{ x: 0, y: 0, z: 0 });
    solid_ball(#{ x: 1.0, y: 16.4, z: -9, size: 3.4, color: "#fff3c8", look: "glow" });
    for r in 0..12 { solid_model("room " + r, #{ x: (r % 3) * 5.0 + 3.0, y: (r / 3) * 3.0, z: 18.0 - (r / 3) * 5.0 }); }
    let me = this.me; let mx = (me.room % 3) * 5.0 + 3.0 + me.x; let my = (me.room / 3) * 3.0; let mz = 18.0 - (me.room / 3) * 5.0 + me.z;
    // (Behind a page, nobody could be seen)
    let paged = ["board", "name", "how", "type"].contains(this.mode);
    if !paged { this.draw_portraits(mx, my + 0.6); }
    // Dust sheets over the rooms that aren't in this mystery
    for r in 0..12 { if !this.m.rooms.contains(r) { let x = (r % 3) * 5.0 + 3.0; let y = (r / 3) * 3.0; let z = 18.0 - (r / 3) * 5.0; for s in 0..2 { solid_can(#{ x: x + [-1.45, 1.45][s], y: y + 0.6, z: z - 1.3, w: 1.7, h: 1.2, top: 0.72, round: 0.2, color: "#b9b3dc" }); } } }
    for g in 0..this.folk.len() {
        let at = this.m.goos[g]; let f = this.folk[g]; let p = this.stand_of(g); let r = at.stand; let x = (r % 3) * 5.0 + 3.0 + p[0]; let z = 18.0 - (r / 3) * 5.0 + p[1];
        if paged || !this.seen_in(r) { continue; }
        let caught = this.shown.contains(g); let facing = if this.who == g && this.near > 0.0 { 0.0 } else { limit((mx - x) * 14.0, -50.0, 50.0) };
        solid_goo(#{ name: "suspect " + g, x: x, y: (r / 3) * 3.0, z: z, size: 1.02, color: f.color, marks: ["spots", "stripes", "patches", "swirl"][f.mark], mark: f.ink, wears: f.wears, eyes: f.eyes, turn: facing, mood: if caught { "worried" } else { "happy" } });
    }
    let size = if me.room != me.to { 1.0 - me.hop * 2.0 } else if me.up == true { me.hop * 2.0 - 1.0 } else { 1.0 };
    if this.near < 0.5 { solid_goo(#{ name: "you", x: mx, y: my, z: mz, w: 0.95 * (2.0 - size), h: 0.95 * max(size, 0.06), d: 0.95, color: "hero", turn: me.turn * 0.6, wears: ["scarf"] }); }
}

/* ---- Things to turn around, with a mark on their backs ---- */

fn build_thing(kind) {
    switch kind {
        "stand" => { stand_can(0, -0.9, 0, 1.3, 0.16, 0.8, "#d8c8f0"); put_rod(0, -0.35, 0, 0.3, 1.0, "#c2aee6", 0, 0); stand_can(0, 0.1, 0, 2.3, 0.14, 1.0, "#e9ddff"); for i in 0..12 { let a = i * 0.5236; stand_egg(sin(a) * 1.1, 0.02, cos(a) * 1.1, 0.24, 0.22, 0.24, "#ffb3d1"); } for i in 0..6 { stand_egg(-0.6 + i * 0.25, 0.24, (i % 3) * 0.3 - 0.3, 0.14, 0.1, 0.14, "#f0c890"); } stand_box(0.3, 0.24, 0.1, 0.3, 0.3, 0.2, "#fff3dc"); }
        "pot" => { stand_can(0, -0.8, 0, 1.5, 1.5, 1.08, "#8fa7bd"); for i in 0..2 { stand_can(0, -0.7 + i * 1.25, 0, 1.68, 0.1, 1.0, "#c9d6e6"); } stand_can(0, 0.62, 0, 1.4, 0.1, 1.0, "#4fc06a", "jelly"); for i in 0..3 { stand_egg(0.45 - i * 0.4, 0.15 - i * 0.12, 0.72, 0.2, 0.7, 0.14, "#4fc06a", "jelly"); } put_rod(0.3, 1.0, 0.1, 0.12, 1.1, "#e07a4a", 0, 24); solid_can(#{ x: 0, y: 0.75, z: 0, w: 1.7, h: 0.05, color: "#c9d6e6", tilt: 75 }); }
        "jar" => { stand_can(0, -0.9, 0, 1.4, 1.5, 1.0, fade("#a8c8ff", 0.45)); stand_can(0, -0.92, 0, 1.45, 0.12, 1.0, "#cfe0ff"); stand_can(0, 0.6, 0, 1.1, 0.2, 1.05, "#cfe0ff"); stand_can(0, 0.95, 0.2, 1.2, 0.18, 1.0, "#b8744f"); stand_box(0, -0.45, 0.69, 0.8, 0.5, 0.06, "#fff8ea"); stand_egg(-0.15, -0.3, 0.72, 0.1, 0.14, 0.05, "#3a2a5a"); stand_egg(0.15, -0.3, 0.72, 0.1, 0.14, 0.05, "#3a2a5a"); }
        "mold" => { stand_can(0, -0.7, 0, 2.0, 0.5, 0.8, "#e0a064"); stand_can(0, -0.2, 0, 1.6, 0.5, 0.75, "#eab37a"); stand_can(0, 0.3, 0, 1.1, 0.45, 0.6, "#f2c48e"); for i in 0..10 { let a = i * 0.628; stand_egg(sin(a) * 0.86, -0.65, cos(a) * 0.86, 0.34, 0.6, 0.34, "#e0a064"); } stand_egg(0.3, 0.6, 0.1, 0.5, 0.3, 0.4, "#d23c5e", "jelly"); }
        "clock" => { stand_can(0, -0.75, 0, 1.5, 1.2, 0.62, "#ffc83d"); stand_can(0, -0.85, 0, 1.75, 0.18, 0.95, "#e0a93a"); stand_egg(0, 0.35, 0, 0.42, 0.42, 0.42, "#ffc83d"); put_rod(0, 0.95, 0, 0.16, 0.5, "#8a4f3f", 0, 0); stand_egg(0, -1.05, 0, 0.34, 0.34, 0.34, "#b07a2a"); }
        "duster" => { put_rod(0, -0.45, 0, 0.16, 1.7, "#8a4f3f", 0, 12); for i in 0..16 { let a = i * 2.4; let y = 0.1 + (i % 4) * 0.28; stand_egg(0.12 + sin(a) * 0.32, y, cos(a) * 0.32, 0.5, 0.62, 0.5, if i % 2 == 0 { "#ff8fb8" } else { "#ffb3d1" }); } }
        "teapot" => { stand_egg(0, -0.8, 0, 1.7, 1.4, 1.6, "#5aa6e8"); stand_can(0, 0.5, 0, 0.8, 0.16, 0.7, "#ffc83d"); stand_egg(0, 0.62, 0, 0.26, 0.26, 0.26, "#ffc83d"); solid_can(#{ x: 1.0, y: 0.05, z: 0, w: 0.4, h: 0.9, top: 0.55, color: "#5aa6e8", roll: 48 }); for i in 0..6 { let a = 0.6 + i * 0.4; stand_egg(-0.8 - sin(a) * 0.38, -0.28 + cos(a) * 0.45, 0, 0.24, 0.26, 0.24, "#ffc83d"); } for i in 0..5 { stand_egg(-0.4 + i * 0.2, -0.25 + (i % 2) * 0.2, 0.72, 0.16, 0.16, 0.1, "#ffffff"); } }
        "boot" => { stand_box(-0.1, -0.2, 0, 0.75, 1.3, 0.7, "#d2405f"); stand_egg(0.25, -0.95, 0, 1.6, 0.8, 0.8, "#d2405f"); stand_egg(0.85, -0.85, 0, 0.5, 0.56, 0.7, "#ffc83d"); for i in 0..3 { stand_box(-0.1, 0.0 + i * 0.36, 0, 0.78, 0.16, 0.73, "#ffffff"); } stand_box(-0.1, 1.02, 0, 0.86, 0.22, 0.8, "#ffc83d"); }
        "trophy" => { stand_can(0, -0.9, 0, 1.1, 0.24, 0.85, "#5a4a8c"); put_rod(0, -0.45, 0, 0.2, 0.5, "#ffc83d", 0, 0); solid_can(#{ x: 0, y: 0.25, z: 0, w: 0.7, h: 1.0, top: 1.9, round: 0.05, color: "#ffc83d" }); for s in 0..2 { for i in 0..5 { let a = 0.3 + i * 0.55; stand_egg([-0.6, 0.6][s] + sin(a) * [-0.3, 0.3][s], 0.1 + cos(a) * 0.34, 0, 0.17, 0.2, 0.17, "#e0a93a"); } } solid_star(#{ x: 0, y: 0.35, z: 0.62, w: 0.5, h: 0.5, d: 0.15, color: "#fff3c8" }); }
        _ => { stand_box(0, -0.8, 0, 1.8, 1.3, 1.2, "#8a5bd6"); for i in 0..2 { stand_box([-0.65, 0.65][i], -0.82, 0, 0.2, 1.36, 1.26, "#ffc83d"); } stand_box(0, 0.5, 0, 1.9, 0.16, 1.3, "#a57be8"); stand_box(0, -0.1, 0.62, 0.36, 0.4, 0.1, "#ffc83d"); }
    }
    // What it's all about: a small bright thing stuck to its back
    solid_ball(#{ x: 0, y: -0.1, z: -0.84, w: 0.36, h: 0.36, d: 0.2, color: "#7dffcf", look: "glow" }); solid_star(#{ x: 0, y: -0.1, z: -0.93, w: 0.6, h: 0.6, d: 0.12, color: "#ffe58a", look: "glow" });
}
fn draw_turn() {
    let crime = crime_of(this.m.crime); let kind = "thing " + crime.obj;
    if model(kind) { build_thing(crime.obj); end_model(); }
    camera(0, 1.0, 6.2, 0, -0.05, 0, 38);
    sky("#1b1448", "#4a3a86");
    stand_box(0, -3.2, -1.0, 14, 2.0, 9, "#3b2f6e", "stone"); stand_can(0, -1.2, 0, 3.2, 0.24, 1.0, "#7a63c4"); stand_can(0, -1.34, 0, 3.5, 0.16, 1.0, "#ffc83d");
    for i in 0..5 { stand_box(-4.0 + i * 2.0, -1.2, -4.0, 1.7, 6.5, 0.3, if i % 2 == 0 { "#4a3a86" } else { "#55449a" }); } candle(-1.35, -0.96, 0.5); candle(1.35, -0.96, 0.3);
    solid_model(kind, #{ x: 0, y: 0.15, z: 0, turn: this.look.yaw, tilt: this.look.tilt });
    title_bar(capital(crime.turn), "Drag to turn it. Something is stuck to it.");
    let y = 1.3; let part = limit((this.facing() + 1.0) / 1.72, 0.0, 1.0); bar(if this.look.seen > 0.0 { 1.0 } else { part }, 0.3, y, 0.4, 0.045, if this.look.seen > 0.0 { "good" } else { "gold" });
    this.draw_two("Put It Back", "◀ Turn", "Turn ▶");
}
fn draw_two(a, b, c) { let list = []; for q in this.spots() { if q.y > 1.4 { list.push(q); } } draw_button(list[0], a, "off", true); draw_button(list[1], b, "button", true); if list.len() > 2 && c != "" { draw_button(list[2], c, "button", true); } }
fn title_bar(title, says) { rect(0.03, 0.03, 0.94, 0.19, 0.045, "shade"); text(title, 0.5, 0.08, fits(title, 0.86, 0.058), "light"); if says != "" { text_box(says, 0.055, 0.112, 0.89, 0.1, 0.038, "moon"); } }

/* ---- Pictures of clues ---- */

// Whether a place in a square of 12 by 12 is part of a print, and how much. Prints are told apart by their marks, never by color
fn print_at(mark, r, c) {
    let x = (c - 5.5) / 6.0; let y = (r - 5.5) / 6.0;
    // A goo's round body, a little wider at its foot
    let wide = 0.62 + max(y, -0.4) * 0.22; if abs(x) > wide * sqrt(max(1.0 - y * y * 1.05, 0.0)) { return 0.0; }
    let on = switch mark {
        0 => { let near = 9.0; for p in [[2, 4], [2, 8], [5, 2], [5, 6], [6, 9], [8, 4], [9, 8]] { near = min(near, distance(r, c, p[0], p[1])); } near < 1.25 }
        1 => (r + 1) % 3 == 0,
        2 => distance(r, c, 3.0, 3.5) < 2.3 || distance(r, c, 7.0, 8.0) < 2.5 || distance(r, c, 10.0, 3.5) < 1.4,
        _ => { let far = distance(r, c, 5.5, 5.5); let a = atan(c - 5.5, r - 5.5) / 6.283; let turn = far / 2.3 - a; let part = turn - turn.floor(); part < 0.45 }
    };
    if on { 1.0 } else { 0.32 }
}
fn mark_pic(mark, x, y, s, color) {
    for r in 0..12 { for c in 0..12 { let v = print_at(mark, r, c); if v > 0.0 { let d = s / 12.0 * if v > 0.5 { 1.05 } else { 0.5 }; plain_oval(x + (c + 0.5) * s / 12.0 - d / 2.0, y + (r + 0.5) * s / 12.0 - d / 2.0, d, d, color); } } }
}
// The marks themselves, small enough to stand beside a face
fn mark_chip(mark, x, y, s, color) {
    switch mark {
        0 => { for p in [[0.18, 0.2], [0.62, 0.12], [0.4, 0.46], [0.08, 0.62], [0.72, 0.58]] { plain_oval(x + p[0] * s, y + p[1] * s, s * 0.27, s * 0.27, color); } }
        1 => { for i in 0..3 { plain_rect(x + s * 0.06, y + s * (0.14 + i * 0.28), s * 0.88, s * 0.14, color); } }
        2 => { plain_oval(x + s * 0.05, y + s * 0.08, s * 0.5, s * 0.42, color); plain_oval(x + s * 0.48, y + s * 0.44, s * 0.48, s * 0.46, color); }
        _ => { let list = []; for i in 0..14 { let a = i * 0.72; let d = 0.05 + i * 0.031; list.push([x + s * (0.5 + sin(a) * d), y + s * (0.5 + cos(a) * d)]); } tube(list, s * 0.11, color); }
    }
}
fn trace_chip(n, x, y, s, color) {
    switch n {
        0 => { tube([[x + s * 0.08, y + s * 0.3], [x + s * 0.35, y + s * 0.5], [x + s * 0.65, y + s * 0.5], [x + s * 0.92, y + s * 0.3]], s * 0.2, color); tube([[x + s * 0.62, y + s * 0.5], [x + s * 0.7, y + s * 0.92]], s * 0.2, color); }
        1 => { ring(x, y + s * 0.3, s * 0.44, s * 0.44, s * 0.09, color); ring(x + s * 0.56, y + s * 0.3, s * 0.44, s * 0.44, s * 0.09, color); line(x + s * 0.42, y + s * 0.5, x + s * 0.58, y + s * 0.5, s * 0.08, color); }
        2 => { tube([[x + s * 0.08, y + s * 0.22], [x + s * 0.08, y + s * 0.78], [x + s * 0.92, y + s * 0.22], [x + s * 0.92, y + s * 0.78], [x + s * 0.08, y + s * 0.22]], s * 0.13, color); plain_oval(x + s * 0.36, y + s * 0.36, s * 0.28, s * 0.28, color); }
        _ => { plain_triangle(x + s * 0.06, y + s * 0.1, s * 0.88, s * 0.82, color); plain_oval(x + s * 0.38, y + s * 0.04, s * 0.24, s * 0.24, color); }
    }
}
fn clock_pic(x, y, s, t) { plain_oval(x, y, s, s, "gold"); plain_oval(x + s * 0.09, y + s * 0.09, s * 0.82, s * 0.82, "paper"); let mx = x + s / 2.0; let my = y + s / 2.0; line(mx, my, mx, my - s * 0.32, s * 0.06, "ink"); let a = (7 + t) * 0.5236; line(mx, my, mx + sin(a) * s * 0.22, my - cos(a) * s * 0.22, s * 0.09, "bad"); }
// The manor from the front, with some of its rooms lit
fn manor_pic(x, y, s, lit) { for r in 0..12 { plain_rect(x + (r % 3) * s * 0.34, y + (3 - r / 3) * s * 0.255, s * 0.31, s * 0.225, if lit.contains(r) { "gold" } else { "dim" }); } }
fn face_pic(f, x, y, s, mood) { goo(#{ x: x, y: y, size: s, color: f.color, eyes: f.eyes, mood: mood, loose: 0 }); }
// `s` is how large the picture is
fn clue_pic(m, folk, c, x, y, s) {
    rect(x, y, s, s, s * 0.14, "#d9cff6");
    let a = x + s * 0.1; let b = y + s * 0.1; let w = s * 0.8;
    switch c.k {
        "stuff" => { let one = content("stuff")[c.n]; pool(a, b + w * 0.2, w * 0.62, w * 0.5, w * 0.2, one[1]); pool(a + w * 0.56, b + w * 0.5, w * 0.4, w * 0.36, w * 0.15, one[1]); }
        "storey" => { let lit = []; for i in 0..3 { lit.push(c.n * 3 + i); } manor_pic(a, b, w, lit); }
        "side" => { let lit = []; for i in 0..4 { lit.push(c.n + i * 3); } manor_pic(a, b, w, lit); }
        "shut" => { manor_pic(a, b, w, [c.r]); sign("cross", x + s * 0.55, y + s * 0.52, s * 0.42, s * 0.42, "bad"); }
        "mark" => mark_pic(c.n, a, b, w, "ink"),
        "unmark" => { mark_pic(c.n, a, b, w, "soft"); sign("cross", x + s * 0.55, y + s * 0.52, s * 0.42, s * 0.42, "bad"); }
        "trace" => trace_chip(c.n, a + w * 0.08, b + w * 0.05, w * 0.84, "ink"),
        "untrace" => { trace_chip(c.n, a + w * 0.08, b + w * 0.05, w * 0.84, "soft"); sign("cross", x + s * 0.55, y + s * 0.52, s * 0.42, s * 0.42, "bad"); }
        "whole" => { clock_pic(a, b, w, c.at); sign("check", x + s * 0.56, y + s * 0.55, s * 0.4, s * 0.4, "good"); }
        "gone" => { clock_pic(a, b, w, c.at); sign("cross", x + s * 0.55, y + s * 0.55, s * 0.42, s * 0.42, "bad"); }
        "seat" => { manor_pic(a, b, w * 0.62, [c.r]); face_pic(folk[c.g], x + s * 0.42, y + s * 0.42, s * 0.54, "happy"); clock_pic(x + s * 0.68, y + s * 0.06, s * 0.28, c.at); }
        "note" => { plain_rect(a + w * 0.08, b, w * 0.84, w, "paper"); for i in 0..5 { plain_rect(a + w * 0.18, b + w * (0.14 + i * 0.16), w * (0.62 - (i % 2) * 0.2), w * 0.05, if i < 3 { "soft" } else { "tile2" }); } sign("drop", a + w * 0.54, b + w * 0.56, w * 0.28, w * 0.32, "ink"); }
        _ => face_pic(folk[c.g], a, b, w, "happy")
    }
}
// A whole clue card: its picture, what it says, and what that means
fn draw_clue(c, id, x, y, w, h, big) {
    let m = this.m; let s = if big { 0.34 } else { min(h - 0.03, 0.2) };
    if big {
        clue_pic(m, this.folk, c, 0.5 - s / 2.0, y + 0.03, s);
        text(clue_title(m, this.folk, id, c), 0.5, y + s + 0.085, 0.05, "button");
        text_box(clue_text(m, this.folk, c), x + 0.04, y + s + 0.12, w - 0.08, 0.19, 0.043, "ink");
        rect(x + 0.03, y + s + 0.32, w - 0.06, 0.12, 0.03, "tile"); text_box(clue_so(m, this.folk, c), x + 0.05, y + s + 0.328, w - 0.1, 0.104, 0.044, "ink");
    } else {
        clue_pic(m, this.folk, c, x + 0.015, y + 0.015, s);
        text_box(clue_so(m, this.folk, c), x + s + 0.03, y + 0.01, w - s - 0.05, h - 0.02, if c.k == "says" { 0.036 } else { 0.042 }, "ink");
    }
}
fn draw_dust() {
    let k = this.look.c; let c = this.m.clues[k]; let crime = crime_of(this.m.crime);
    title_bar(capital(crime.dust), "Rub it with powder, and see who touched it.");
    rect(0.08, 0.38, 0.84, 0.84, 0.09, "#c9b8ee"); rect(0.105, 0.405, 0.79, 0.79, 0.075, "#554a86"); glow(0.16, 0.44, 0.4, 0.3, 0.2, "#ffffff30");
    let soft = c.k == "unmark";
    for r in 0..12 { for q in 0..12 {
        let x = 0.14 + q * 0.06; let y = 0.44 + r * 0.06;
        if this.look.dust[r][q] == 0 { plain_oval(x + 0.022, y + 0.022, 0.016, 0.016, "#ffffff18"); continue; }
        let v = if soft { if print_at(3, r, q) > 0.0 { 0.35 + luck(r * 12 + q) * 0.4 } else { 0.0 } } else { print_at(c.n, r, q) };
        let d = if v > 0.5 { 0.062 } else if v > 0.0 { 0.034 } else { 0.012 }; let g = d * grow("dust " + (r * 12 + q)); plain_oval(x + 0.03 - g / 2.0, y + 0.03 - g / 2.0, g, g, if v > 0.0 { "paper" } else { "#ffffff50" });
    } }
    this.draw_two("Leave It", "Puff of Powder", "");
}
fn draw_card_page() {
    let id = this.cards[this.at]; let c = this.card_now(id);
    plain_rect(-3, -1, 7, 4, "#17123899"); rect(0.05, 0.24, 0.9, 0.99, 0.06, "shade"); rect(0.065, 0.255, 0.87, 0.96, 0.05, "panel");
    this.draw_clue(c, id, 0.065, 0.27, 0.87, 0.8, true);
    draw_button(this.spots()[0], "Onto the Case Board", "button", true);
}

/* ---- Puzzles ---- */

fn gear_pic(x, y, r, color, a) {
    let n = 5 + (r / 0.012).round().to_int(); n = limit(n, 8, 18);
    for i in 0..n { let b = a + i * 360.0 / n; let q = b / 57.3; let w = r * 0.24; rect(x + sin(q) * r * 0.99 - w / 2.0, y - cos(q) * r * 0.99 - w / 2.0, w, w, w * 0.2, color, b); }
    oval(x - r, y - r, r * 2.0, r * 2.0, color); plain_oval(x - r * 0.62, y - r * 0.62, r * 1.24, r * 1.24, mix(color, "#000000", 0.25));
    for i in 0..3 { let q = (a + i * 60.0) / 57.3; line(x - sin(q) * r * 0.6, y + cos(q) * r * 0.6, x + sin(q) * r * 0.6, y - cos(q) * r * 0.6, r * 0.16, color); } oval(x - r * 0.22, y - r * 0.22, r * 0.44, r * 0.44, "paper");
}
fn note_name(i) { ["star", "moon", "drop", "leaf", "heart", "sun"][i] }
fn note_color(i) { ["#ffc83d", "#cfe0ff", "#58b8f0", "#6fcf6a", "#ff7a9c", "#ff9a3c"][i] }
fn draw_puzzle() {
    let lock = this.m.locks[this.lock]; let k = lock.kind; let p = this.p; let about = content("puzzles")[k];
    plain_rect(-3, -1, 7, 4, "#171238b0"); title_bar(about.name, about.how);
    rect(0.035, 0.385, 0.93, 0.985, 0.06, "#cdbcf6"); rect(0.05, 0.4, 0.9, 0.955, 0.05, "glass");
    let words = "It opens the " + room_name(lock.to[0]) + if lock.to.len() > 1 { " and the " + room_name(lock.to[1]) } else { "" }; if this.tip == "" { hint(words, 0.3); }
    switch k {
        "gears" => {
            let going = true; let way = 1.0;
            for i in 0..p.r.len() {
                let x = p.at[i][0]; let y = p.at[i][1]; let last = i == p.r.len() - 1;
                if i > 0 { going = going && p.now[i] > 0 && p.now[i] + p.now[i - 1] == p.r[i] + p.r[i - 1]; way = -way; }
                if p.now[i] == 0 { plain_oval(x - 0.045, y - 0.045, 0.09, 0.09, "#1f1748"); oval(x - 0.017, y - 0.017, 0.034, 0.034, "gold"); text("" + i, x, y + 0.062, 0.034, "moon"); continue; }
                let hit = i > 0 && p.now[i - 1] > 0 && p.now[i] + p.now[i - 1] > p.r[i] + p.r[i - 1];
                gear_pic(x, y, p.now[i] * p.one * 0.94, if i == 0 { "gold" } else if last { "#ff8a5c" } else if hit { "bad" } else { "#9fb4e8" }, if going { this.spin * way * 2.0 / p.now[i] } else { 0.0 });
            }
            hint(if p.now.contains(0) { "Put a wheel on every peg" } else { "Red wheels are too big to fit" }, 1.28);
        }
        "picture" => { for i in 0..9 { let n = p.now[i]; let x = 0.11 + (i % 3) * 0.26; let y = 0.44 + (i / 3) * 0.26; let up = if p.sel == i { 0.012 } else { 0.0 }; if p.sel == i { rect(x - 0.012, y - 0.012, 0.284, 0.284, 0.02, "gold"); } art_piece(x + 0.004 + up, y + 0.004 + up, 0.252 - up * 2.0, 0.252 - up * 2.0, [(p.art % 2) * 0.5 + (n % 3) / 6.0, (p.art / 2) * 0.5 + (n / 3) / 6.0, 1.0 / 6.0, 1.0 / 6.0], [0, 0, 0, 0]); } }
        "tune" => {
            let n = p.notes.len() / 3;
            for a in 0..3 {
                let which = p.order[a]; let y = 0.44 + a * 0.165; let on = p.done / n == which;
                rect(0.09, y, 0.82, 0.148, 0.03, if on { "paper" } else { "tile2" }); for i in 0..which + 1 { sign("crown", 0.115 + i * 0.07, y + 0.044, 0.062, 0.062, "gold"); }
                for i in 0..n { let note = p.notes[which * n + i]; let x = 0.36 + i * 0.5 / n; let done = which * n + i < p.done; rect(x, y + 0.02, 0.5 / n - 0.02, 0.108, 0.02, if done { "good" } else { "#4a3f8a" }); let s = 0.078; sign(note_name(note), x + (0.5 / n - 0.02 - s) / 2.0, y + 0.035, s, s, note_color(note)); }
            }
            for i in 0..6 { let x = 0.08 + i * 0.14; let down = pressing("key " + i); rect(x, 0.98 + if down { 0.012 } else { 0.0 }, 0.134, 0.35, 0.022, "paper"); sign(note_name(i), x + 0.027, 1.21, 0.08, 0.08, mix(note_color(i), "#3a2a5a", 0.25)); }
        }
        "scales" => {
            let sum = 0; for i in 0..p.w.len() { if p.on[i] { sum += p.w[i]; } }
            let lean = glide("lean", limit((sum - p.box) * 0.012, -0.09, 0.09));
            rect(0.485, 0.6, 0.03, 0.4, 0.015, "gold"); rect(0.36, 0.985, 0.28, 0.045, 0.02, "gold"); line(0.24, 0.62 - lean, 0.76, 0.62 + lean, 0.024, "gold"); oval(0.465, 0.585, 0.07, 0.07, "#fff3c8");
            for s in 0..2 { let x = [0.24, 0.76][s]; let y = 0.62 + [-lean, lean][s]; line(x, y, x - 0.12, y + 0.24, 0.007, "moon"); line(x, y, x + 0.12, y + 0.24, 0.007, "moon"); rect(x - 0.16, y + 0.235, 0.32, 0.035, 0.017, "#e0a93a"); }
            let y = 0.855 - lean; rect(0.15, y - 0.15, 0.18, 0.15, 0.02, "#8a5bd6"); rect(0.225, y - 0.15, 0.03, 0.15, 0.0, "gold"); text("?", 0.19, y - 0.075, 0.07, "light");
            let x = 0.62; let row = 0; for i in 0..p.w.len() { if p.on[i] { let s = 0.066; rect(x, 0.853 + lean - (row + 1) * s, s - 0.004, s - 0.004, 0.012, "#58b8f0"); text("" + p.w[i], x + s / 2.0, 0.856 + lean - (row + 0.5) * s, 0.038, "ink"); x += s; if x > 0.85 { x = 0.62; row += 1; } } }
            hint(if sum == p.box { "Level!" } else if sum > p.box { "Too heavy" } else if sum == 0 { "How heavy is the box?" } else { "Too light" }, 1.075);
            for b in this.spots() { if !b.id.starts_with("weight") { continue; } let i = parse_int(b.id.sub_string(7)); if p.on[i] { dent(b.x, b.y, b.w, b.h, 0.03, "#4a3f8a"); } else { rect(b.x, b.y + 0.02, b.w, b.h - 0.02, 0.025, "#58b8f0"); ring(b.x + b.w / 2.0 - 0.025, b.y, 0.05, 0.05, 0.01, "#58b8f0"); } text("" + p.w[i], b.x + b.w / 2.0, b.y + 0.115, 0.055, if p.on[i] { "off" } else { "ink" }); }
        }
        "light" => {
            let s = 0.78 / p.n; let go_on = beam(p); let at = |v, start| start + (v + 0.5) * s;
            for r in 0..p.n { for c in 0..p.n { rect(0.133 + c * s, 0.443 + r * s, s - 0.006, s - 0.006, 0.014, if (r + c) % 2 == 0 { "#43387e" } else { "#3b3172" }); } }
            let was = (); for q in go_on.way { let x = 0.13 + (limit(q[1], -0.55, p.n - 0.45) + 0.5) * s; let y = 0.44 + (limit(q[0], -0.55, p.n - 0.45) + 0.5) * s; if was != () { line(was[0], was[1], x, y, 0.042, "#cfe0ff40"); line(was[0], was[1], x, y, 0.016, "#f4f8ff"); } was = [x, y]; }
            sign("moon", 0.055, 0.44 + (p.row + 0.5) * s - 0.035, 0.07, 0.07, "#fff3c8");
            for r in 0..p.n { for c in 0..p.n { let g = p.grid[r][c]; let x = 0.13 + (c + 0.5) * s; let y = 0.44 + (r + 0.5) * s; if g == 3 { sign("gem", x - s * 0.36, y - s * 0.36, s * 0.72, s * 0.72, if go_on.hit { "gold" } else { "#7dffcf" }); } else if g > 0 { let a = glide("mirror " + (r * p.n + c), if g == 1 { -45.0 } else { 45.0 }) / 57.3; let d = s * 0.38; line(x - cos(a) * d, y - sin(a) * d, x + cos(a) * d, y + sin(a) * d, s * 0.2, "gold"); line(x - cos(a) * d, y - sin(a) * d, x + cos(a) * d, y + sin(a) * d, s * 0.1, "#eaf4ff"); } } }
            hint(if go_on.hit { "Moonlight!" } else { "Every mirror turns with a tap" }, 1.29);
        }
        "lift" => {
            for f in 0..10 { let y = 1.27 - f * 0.088; rect(0.12, y - 0.042, 0.36, 0.08, 0.014, if f == p.to { "#ffc83d60" } else { "#43387e" }); text("" + f, 0.075 + 0.02, y, 0.04, "moon"); if f == p.to { sign("star", 0.39, y - 0.036, 0.072, 0.072, "gold"); } }
            let y = glide("lift", 1.27 - p.now * 0.088); line(0.26, 0.42, 0.26, y - 0.03, 0.008, "moon"); rect(0.16, y - 0.04, 0.2, 0.076, 0.014, "#ff8a5c"); goo(#{ name: "dish", x: 0.225, y: y - 0.036, size: 0.066, color: "hero" });
            for b in this.spots() { if !b.id.starts_with("cord") { continue; } let up = b.id == "cord up"; let can_go = if up { p.now + p.up < 10 } else { p.now >= p.down }; line(b.x + b.w / 2.0, if up { 0.42 } else { b.y - 0.02 }, b.x + b.w / 2.0, b.y + 0.05, 0.014, "#e0a93a"); rect(b.x, b.y + 0.03, b.w, b.h - 0.03, 0.05, if can_go { if up { "good" } else { "button" } } else { "off" }); sign("arrow", b.x + b.w / 2.0 - 0.05, b.y + 0.065, 0.1, 0.1, "light", if up { -90 } else { 90 }); text(if up { "Up " + p.up } else { "Down " + p.down }, b.x + b.w / 2.0, b.y + 0.25, 0.06, "light"); }
        }
        _ => {
            for i in 0..9 {
                let x = 0.11 + (i % 3) * 0.265; let y = 0.43 + (i / 3) * 0.275; let up = p.up[i];
                rect(x, y, 0.25, 0.262, 0.02, if up { "gold" } else { "#8a78c4" }); rect(x + 0.016, y + 0.016, 0.218, 0.23, 0.012, if up { "#5a4aa8" } else { "#2b2358" });
                goo(#{ name: "face " + i, x: x + 0.045, y: y + 0.07, size: 0.16, color: ["#e2574c", "#4fa3e8", "#7ddc9a", "#ffcf3a", "#b06ad8", "#ff8a5c", "#ef6fa6", "#8fa1b8", "#5fbf5a"][i], mood: if up { "surprised" } else { "asleep" }, look_x: if up { wave(0.7, i) } else { 0 } });
            }
            hint(how_many(p.up) + if how_many(p.up) == 1 { " portrait is awake" } else { " portraits are awake" }, 1.303);
        }
    }
    this.draw_two("Back", "Hint", "");
}
// Four small paintings, one in each quarter, for the puzzle in pieces
fn art() {
    // The manor by moonlight
    rect(0, 0, 0.5, 0.5, 0, "#2a2466"); oval(0.34, 0.05, 0.1, 0.1, "#fff3c8"); for i in 0..12 { plain_oval(0.02 + luck(i) * 0.46, 0.02 + luck(i + 7) * 0.2, 0.007, 0.007, "#ffffff"); } oval(-0.1, 0.34, 0.7, 0.4, "#2f6a5a"); rect(0.12, 0.2, 0.24, 0.2, 0.004, "#7a63c4"); rect(0.08, 0.14, 0.07, 0.26, 0.004, "#6a54b4"); rect(0.33, 0.14, 0.07, 0.26, 0.004, "#6a54b4"); triangle(0.06, 0.05, 0.11, 0.1, "#d2405f"); triangle(0.31, 0.05, 0.11, 0.1, "#d2405f"); triangle(0.13, 0.12, 0.22, 0.09, "#93406f"); for i in 0..6 { rect(0.155 + (i % 3) * 0.07, 0.235 + (i / 3) * 0.065, 0.032, 0.042, 0.004, "#ffcf7a"); } rect(0.22, 0.36, 0.045, 0.05, 0.004, "#3a2a5a"); rect(0.09, 0.2, 0.04, 0.05, 0.004, "#ffcf7a"); rect(0.345, 0.2, 0.04, 0.05, 0.004, "#ffcf7a"); oval(0.17, 0.41, 0.15, 0.05, "#c9b8ee");
    glow(0.29, 0.0, 0.2, 0.2, 0.08, "#fff3c850"); glow(0.0, 0.38, 0.5, 0.14, 0.06, "#0f0a3060");
    // A ship at sea
    rect(0.5, 0, 0.5, 0.5, 0, "#ffb37a"); oval(0.6, 0.12, 0.16, 0.16, "#ffe58a"); rect(0.5, 0.3, 0.5, 0.2, 0.004, "#2f7fae"); for i in 0..5 { oval(0.48 + i * 0.11, 0.275, 0.13, 0.06, "#4fa3d0"); } rect(0.735, 0.08, 0.012, 0.23, 0.004, "#6a3f2f"); triangle(0.75, 0.09, 0.13, 0.17, "#ffffff"); triangle(0.62, 0.12, 0.11, 0.14, "#ff8fb8"); rect(0.64, 0.28, 0.22, 0.05, 0.004, "#a5443f"); oval(0.65, 0.27, 0.2, 0.1, "#a5443f"); for i in 0..4 { plain_oval(0.67 + i * 0.045, 0.305, 0.022, 0.022, "#ffd27a"); } for i in 0..6 { oval(0.5 + i * 0.09, 0.37 + (i % 2) * 0.05, 0.08, 0.015, "#9fd8f0"); } triangle(0.735, 0.05, 0.06, 0.035, "#d2405f"); oval(0.9, 0.08, 0.08, 0.03, "#fff3dc"); oval(0.52, 0.06, 0.09, 0.03, "#fff3dc");
    glow(0.55, 0.05, 0.26, 0.28, 0.1, "#fff0a860");
    // Tea for two
    rect(0, 0.5, 0.5, 0.5, 0, "#3f8f92"); for i in 0..5 { rect(i * 0.1, 0.5, 0.05, 0.3, 0.004, "#4aa0a2"); } rect(0, 0.82, 0.5, 0.18, 0.004, "#f3efff"); for i in 0..6 { rect(i * 0.09, 0.86, 0.045, 0.045, 0.004, "#ff8fb8"); rect(0.045 + i * 0.09, 0.92, 0.045, 0.045, 0.004, "#ff8fb8"); } oval(0.1, 0.62, 0.24, 0.22, "#5a6ad8"); oval(0.16, 0.6, 0.12, 0.05, "#ffc83d"); plain_oval(0.2, 0.57, 0.04, 0.04, "#ffc83d"); triangle(0.31, 0.65, 0.09, 0.08, "#5a6ad8"); ring(0.045, 0.66, 0.1, 0.12, 0.02, "#ffc83d"); for i in 0..3 { plain_oval(0.15 + i * 0.055, 0.72, 0.03, 0.03, "#ffffff"); } oval(0.35, 0.78, 0.11, 0.08, "#ffffff"); oval(0.365, 0.785, 0.08, 0.025, "#b8744f"); plain_oval(0.39, 0.53, 0.03, 0.08, "#ffffff60"); plain_oval(0.43, 0.6, 0.03, 0.08, "#ffffff60");
    // Flowers in a jug
    rect(0.5, 0.5, 0.5, 0.5, 0, "#5a3f86"); oval(0.56, 0.52, 0.38, 0.38, "#6f52a0"); rect(0.5, 0.88, 0.5, 0.12, 0.004, "#e0a93a"); oval(0.67, 0.74, 0.17, 0.2, "#7fd0e0"); rect(0.71, 0.7, 0.09, 0.08, 0.004, "#7fd0e0"); for i in 0..5 { let x = 0.61 + i * 0.07; let y = 0.6 + abs(i - 2) * 0.035; line(0.755, 0.74, x, y, 0.008, "#6fcf6a"); for k in 0..6 { let a = k * 1.047; plain_oval(x + sin(a) * 0.026 - 0.018, y + cos(a) * 0.026 - 0.018, 0.036, 0.036, ["#ff7a9c", "#ffcf3a", "#ffffff", "#ff9a3c", "#cf9bff"][i]); } plain_oval(x - 0.014, y - 0.014, 0.028, 0.028, "#7a3f2f"); } oval(0.55, 0.9, 0.08, 0.07, "#d2405f"); plain_oval(0.9, 0.91, 0.06, 0.055, "#8fd160");
}

/* ---- The case board, and naming who did it ---- */

fn strike(x, y, w, h) { line(x, y + h, x + w, y, 0.011, "bad"); }
fn draw_board(naming) {
    let m = this.m; let marks = this.marks;
    plain_rect(-3, -1, 7, 4, "#171238d8"); rect(0.012, 0.012, 0.976, 1.42, 0.05, "#a08be0"); rect(0.022, 0.022, 0.956, 1.4, 0.043, "panel");
    let title = if naming { "Who did it?" } else { "Case Board" }; text_left(title, 0.05, 0.072, 0.058, "ink");
    if naming { text_right(["1 star", "2 stars", "3 stars"][this.stars - 1] + " if you're right", 0.95, 0.072, 0.036, "soft"); } else { text_right(this.cards.len() + " of " + (m.clues.len() + m.goos.len()) + " clues", 0.95, 0.072, 0.04, "soft"); }
    for g in 0..m.goos.len() {
        let b = this.who_box(g); let f = this.folk[g]; let on = marks.who[g] || naming; let chosen = naming && this.pick.who == g;
        rect(b.x, b.y, b.w, b.h, 0.024, if chosen { "gold" } else { "tile" });
        let s = min(b.w * 0.78, 0.115); goo(#{ name: "board " + g, x: b.x + (b.w - s) / 2.0, y: b.y + 0.012, size: s, color: if on { f.color } else { mix(f.color, "#d8d2ec", 0.7) }, eyes: f.eyes, mood: if chosen { "surprised" } else if on { "happy" } else { "sleepy" } });
        let i = min(b.w * 0.36, 0.05); mark_chip(f.mark, b.x + b.w / 2.0 - i - 0.006, b.y + 0.135, i, if on { "ink" } else { "off" }); trace_chip(f.trace, b.x + b.w / 2.0 + 0.006, b.y + 0.135, i, if on { "ink" } else { "off" });
        let short = f.name.split(" "); text(short[short.len() - 1], b.x + b.w / 2.0, b.y + 0.213, fits(short[short.len() - 1], b.w - 0.02, 0.034), if on { "ink" } else { "off" });
        if !on { strike(b.x + b.w * 0.15, b.y + 0.02, b.w * 0.7, 0.1); }
    }
    for r in 0..12 {
        let b = where_box(r); let used = m.rooms.contains(r); let on = used && (marks.where[r] || naming); let chosen = naming && this.pick.where == r;
        rect(b.x, b.y, b.w, b.h, 0.014, if !used { "#e6e1f4" } else if chosen { "gold" } else if on { "#5a4aa8" } else { "tile2" });
        if used { text_box(short_name(r), b.x + 0.004, b.y + 0.004, b.w - 0.008, b.h - 0.008, 0.031, if chosen { "ink" } else if on { "light" } else { "off" }); if !on { strike(b.x + 0.03, b.y + 0.015, b.w - 0.06, b.h - 0.03); } }
    }
    for t in 0..3 {
        let b = when_box(t); let on = marks.when[t]; if naming { if t == 0 { text_box("Pick one of each. All three have to be right.", 0.65, 0.42, 0.3, 0.3, 0.042, "soft"); } continue; }
        rect(b.x, b.y, b.w, b.h, 0.024, if on { "tile" } else { "tile2" }); clock_pic(b.x + 0.014, b.y + 0.012, 0.086, t); text(capital(hours()[t]), b.x + 0.2, b.y + b.h / 2.0, 0.046, if on { "ink" } else { "off" }); if !on { strike(b.x + 0.03, b.y + 0.02, b.w - 0.06, b.h - 0.04); }
    }
    for i in 0..m.reasons.len() {
        let b = this.why_box(i); let on = marks.why[i] || naming; let chosen = naming && this.pick.why == i;
        rect(b.x, b.y, b.w, b.h, 0.02, if chosen { "gold" } else if on { "tile" } else { "tile2" }); let words = capital(why_of(m, i)[0]); text(words, 0.5, b.y + b.h / 2.0 + 0.002, fits(words, 0.88, 0.039), if on { "ink" } else { "off" });
        if !on { line(0.1, b.y + b.h / 2.0, 0.9, b.y + b.h / 2.0, 0.008, "bad"); }
    }
    let spots = this.spots();
    if naming { this.draw_two("Not Yet", "They Did It!", ""); 
        let q = this.pick; let y = 1.11; rect(0.04, y, 0.92, 0.28, 0.035, "#ffffff");
        if q.who >= 0 { face_pic(this.folk[q.who], 0.06, y + 0.035, 0.2, "surprised"); } else { text("?", 0.16, y + 0.14, 0.17, "button"); }
        let says = (if q.who >= 0 { this.folk[q.who].name } else { "Somebody" }) + " did it in " + (if q.where >= 0 { "the " + room_name(q.where) } else { "some room" }) + ", " + (if q.why >= 0 { why_of(m, q.why)[0] } else { "for some reason" }) + ".";
        text_box(if this.tip != "" { this.tip } else { says }, 0.28, y + 0.02, 0.66, 0.24, 0.05, if this.tip != "" { "bad" } else { "ink" }); return;
    }
    if this.cards.is_empty() { text_box("Clues gather here by themselves. Cross out who, where, when, and why, until one of each is left.", 0.08, 1.12, 0.84, 0.24, 0.044, "soft"); }
    else {
        let id = this.cards[this.at]; let c = this.card_now(id); let y = 1.095; let odd = this.misfit(); let sees = this.help && this.has_use(id); let wrong = this.help && odd != () && (odd[1] == id || id == "g" + odd[0]);
        rect(0.03, y, 0.94, 0.315, 0.03, if wrong { "bad" } else if sees { "gold" } else { "#c3b4ee" }); rect(0.038, y + 0.008, 0.924, 0.299, 0.024, "#ffffff");
        text(clue_title(m, this.folk, id, c) + if id.starts_with("g") && this.shown.contains(c.g) { ", put right" } else { "" }, 0.5, y + 0.038, 0.036, "button");
        this.draw_clue(c, id, 0.15, y + 0.05, 0.7, 0.21, false);
        text((this.at + 1) + " of " + this.cards.len() + if wrong { ". Something here doesn't fit!" } else if sees { ". This can cross something out." } else { "" }, 0.5, y + 0.28, 0.032, "soft");
        if this.cards.len() > 1 { for s in 0..2 { let x = [0.085, 0.915][s]; let any = false; if this.help { for k in 0..this.cards.len() { if k != this.at && this.has_use(this.cards[k]) { any = true; } } } sign("arrow", x - 0.035, y + 0.11, 0.07, 0.07, if any { "gold" } else { "button" }, [180, 0][s]); } }
    }
    for b in spots { switch b.id { "close" => draw_button(b, "Back", "off", true), "hint" => draw_button(b, "Hint", "button", true), "name" => draw_button(b, "Name Them", if is_solved(marks) { "good" } else { "button" }, true), "help" => { draw_button(b, "Help Me", if this.help { "gold" } else { "off" }, true); } _ => {} } }
    if this.tip != "" { tip_box(this.tip, 0.004, 0.113); }
}
// A hint at the top, in as much room as it takes
fn tip_box(words, y) { tip_box(words, y, 0.15); }
fn tip_box(words, y, h) { rect(0.02, y, 0.96, h, 0.04, "gold"); rect(0.028, y + 0.008, 0.944, h - 0.016, 0.033, "#fff8e0"); sign("star", 0.045, y + h / 2.0 - 0.032, 0.065, 0.065, "gold"); text_box(words, 0.12, y + 0.01, 0.84, h - 0.02, 0.042, "ink"); }

/* ---- All the screens ---- */

fn thing_pic(kind, x, y, s) {
    // What keeps a room shut, in a small picture
    switch kind {
        "gears" => gear_pic(x + s * 0.5, y + s * 0.5, s * 0.36, "gold", 0.0),
        "picture" => { for i in 0..4 { plain_rect(x + s * (0.1 + (i % 2) * 0.42), y + s * (0.1 + (i / 2) * 0.42), s * 0.38, s * 0.38, ["#ff8fb8", "#58b8f0", "#ffc83d", "#6fcf6a"][i]); } }
        "tune" => { oval(x + s * 0.1, y + s * 0.58, s * 0.36, s * 0.28, "gold"); line(x + s * 0.43, y + s * 0.7, x + s * 0.43, y + s * 0.14, s * 0.08, "gold"); line(x + s * 0.43, y + s * 0.16, x + s * 0.78, y + s * 0.34, s * 0.1, "gold"); }
        "scales" => { line(x + s * 0.1, y + s * 0.3, x + s * 0.9, y + s * 0.3, s * 0.08, "gold"); line(x + s * 0.5, y + s * 0.15, x + s * 0.5, y + s * 0.85, s * 0.08, "gold"); for i in 0..2 { plain_oval(x + s * [0.0, 0.62][i], y + s * 0.5, s * 0.38, s * 0.2, "gold"); } }
        "light" => { sign("moon", x + s * 0.05, y + s * 0.05, s * 0.5, s * 0.5, "#fff3c8"); line(x + s * 0.45, y + s * 0.9, x + s * 0.9, y + s * 0.45, s * 0.14, "#cfe0ff"); }
        "lift" => { sign("arrow", x + s * 0.02, y + s * 0.2, s * 0.6, s * 0.5, "gold", -90); sign("arrow", x + s * 0.4, y + s * 0.3, s * 0.6, s * 0.5, "#58b8f0", 90); }
        _ => goo(#{ x: x + s * 0.12, y: y + s * 0.12, size: s * 0.76, color: "#b06ad8", mood: "surprised" })
    }
}
fn draw_padlock(x, y, s, kind, ready) {
    let c = if ready { "gold" } else { "#8f86b8" };
    ring(x - s * 0.24, y - s * 0.62, s * 0.48, s * 0.6, s * 0.09, c); rect(x - s * 0.42, y - s * 0.28, s * 0.84, s * 0.74, s * 0.14, c); rect(x - s * 0.33, y - s * 0.19, s * 0.66, s * 0.56, s * 0.09, "#2a2058");
    if ready { thing_pic(kind, x - s * 0.23, y - s * 0.14, s * 0.46); } else { plain_oval(x - s * 0.08, y - s * 0.05, s * 0.16, s * 0.16, c); plain_rect(x - s * 0.035, y + s * 0.03, s * 0.07, s * 0.2, c); }
}
// What to do first, in the first two cases
fn coach() {
    if this.tfar > 0.5 || this.n > 2 || this.mode != "house" || this.tip != "" { return ""; }
    let papers = this.paper_cards().len();
    if this.n == 1 {
        if papers == 0 { return "Tap something that sparkles"; }
        if this.asked.is_empty() { return "Tap a goo to hear their story"; }
        if this.open.len() == this.m.free && papers > 2 { return "Tap a padlock to open a room"; }
        if this.found_all() { return "Open the case board, and cross out"; }
    } else if this.misfit() != () && this.shown.is_empty() { return "Somebody's story doesn't fit a clue"; }
    ""
}
fn draw_hud() {
    let title = if this.n < 7 { "Case " + this.n } else { size_name((this.n - 7) % 3) + " " + ((this.n - 7) / 3 + 1) };
    rect(0.03, 0.03, 0.62, 0.085, 0.042, "shade"); let words = title + ": " + crime_of(this.m.crime).t; text(words, 0.34, 0.074, fits(words, 0.58, 0.044), "light"); star_badge(this.stars, 0.68, 0.03, 0.29);
    if this.tfar > 0.5 {
        for r in 0..12 { let at = place3(r, 0.0, 0.3, 1.8); if at == () { continue; } let on = this.open.contains(r); let used = this.m.rooms.contains(r); let w = 0.172; let name = short_name(r); rect(at.x - w / 2.0, at.y - 0.024, w, 0.05, 0.02, if on { "shade" } else { "#17103590" }); text(name, at.x, at.y + 0.002, fits(name, w - 0.02, 0.033), if on { "light" } else if used { "moon" } else { "off" });
            let left = if on { this.unfound(r) } else { 0 }; if left > 0 { sign("star", at.x + w / 2.0 - 0.035, at.y - 0.075, 0.055, 0.055, "gold"); } if used && !on { let i = this.lock_for(r); draw_padlock(at.x, at.y - 0.1, 0.09, this.m.locks[i].kind, this.can_open(i)); } }
        hint("Tap a room to go there", 1.36);
    } else {
        // Sparkles on what nobody has looked at yet
        for i in 0..this.m.clues.len() { let c = this.m.clues[i]; if c.by != () || this.has("c" + i) || !this.open.contains(c.room) { continue; } let p = slot_place(c.slot); let at = place3(c.room, p[0], p[1], p[2] + 0.3); if !in_view(at) { continue; } let s = 0.075 + wave(3.0, i) * 0.012; glow(at.x - 0.07, at.y - 0.07, 0.14, 0.14, 0.07, "#ffe58a60"); sign("star", at.x - s / 2.0, at.y - s / 2.0, s, s, "gold", wave(1.3, i) * 14.0); }
        for g in 0..this.folk.len() { let r = this.m.goos[g].stand; if this.asked.contains(g) || !this.open.contains(r) { continue; } let p = this.stand_of(g); let at = place3(r, p[0], 1.35, p[1]); if in_view(at) { let y = at.y + wave(2.0, g) * 0.006; rect(at.x - 0.05, y - 0.055, 0.1, 0.07, 0.03, "light"); for i in 0..3 { plain_oval(at.x - 0.032 + i * 0.024, y - 0.028, 0.016, 0.016, "ink"); } } }
        for i in 0..this.m.locks.len() { for r in this.m.locks[i].to { if !this.open.contains(r) { let at = place3(r, 0.0, 1.2, 0.0); if in_view(at) { draw_padlock(at.x, at.y, 0.17, this.m.locks[i].kind, this.can_open(i)); let name = room_name(r); let w = name.len() * 0.021 + 0.05; rect(at.x - w / 2.0, at.y + 0.09, w, 0.052, 0.024, "shade"); text(name, at.x, at.y + 0.117, 0.036, "light"); } } } }
    }
    for b in this.tools() {
        rect(b.x, b.y, b.w, b.h, 0.045, if b.id == "board" { "button" } else { "shade" }); let mid = b.x + b.w / 2.0;
        switch b.id {
            "map" => { for r in 0..12 { plain_rect(mid - 0.04 + (r % 3) * 0.028, b.y + 0.022 + (3 - r / 3) * 0.017, 0.025, 0.014, if this.open.contains(r) { "gold" } else { "dim" }); } text(if this.tfar > 0.5 { "Closer" } else { "Manor" }, mid, b.y + 0.113, 0.034, "light"); }
            "board" => { text("Case Board", mid, b.y + 0.05, 0.05, "light"); text(this.cards.len() + " of " + (this.m.clues.len() + this.m.goos.len()) + " clues", mid, b.y + 0.103, 0.036, "light"); }
            "hint" => { text("?", mid, b.y + 0.05, 0.075, "gold"); text("Hint", mid, b.y + 0.113, 0.034, "light"); }
            _ => { for i in 0..3 { rect(mid - 0.035, b.y + 0.025 + i * 0.022, 0.07, 0.013, 0.006, "light"); } text("Cases", mid, b.y + 0.113, 0.034, "light"); }
        }
    }
    let says = this.coach(); if this.tip != "" { tip_box(this.tip, 0.13); } else if this.note != "" { lines_in_pill(this.note, 0.18); } else if says != "" { hint(says, 0.17); }
}
fn draw_ask() {
    let g = this.who; let f = this.folk[g]; let c = this.card_now("g" + g);
    rect(0.03, 0.03, 0.94, 0.085, 0.042, "shade"); text(f.name, 0.5, 0.074, 0.052, "light");
    rect(0.04, 1.02, 0.92, 0.265, 0.05, f.color); rect(0.052, 1.032, 0.896, 0.241, 0.04, "paper");
    for t in 0..3 { let y = 1.075 + t * 0.077; clock_pic(0.075, y - 0.031, 0.062, t); let r = c.where[t]; let fib = this.shown.contains(g) && this.m.goos[g].lie == t; text_left(capital(hours()[t]) + ": " + (if r < 0 { "won't say" } else { room_name(r) }) + if fib { "  (caught!)" } else { "" }, 0.16, y, 0.046, if fib { "bad" } else { "ink" }); }
    let list = this.spots(); draw_button(list[0], "Show a Clue That Doesn't Fit", "button", true); draw_button(list[1], "Why Was It Done?", "good", true); draw_button(list[2], "Goodbye", "off", true);
    if this.tip != "" { tip_box(this.tip, 0.13); }
}
fn draw_show() {
    plain_rect(-3, -1, 7, 4, "#171238b0"); title_bar("Which clue doesn't fit?", "Pick one that shows " + this.folk[this.who].name + " wasn't there.");
    for b in this.spots() { if b.id.starts_with("give ") { rect(b.x, b.y, b.w, b.h, 0.035, "panel"); this.draw_clue(card_of(this.m, b.id.sub_string(5), false), b.id, b.x, b.y, b.w, b.h, false); } else { draw_button(b, if b.id == "later" { "More Clues" } else { "Never Mind" }, if b.id == "later" { "button" } else { "off" }, true); } }
}
fn draw_menu() {
    plain_rect(-3, -1, 7, 4, "#171238a0"); text("Goo Mystery Manor", 0.5, 0.085, 0.085, "light"); text("Six cases, and then as many as you like", 0.5, 0.16, 0.042, "moon");
    for i in 0..6 {
        let x = 0.05 + (i % 2) * 0.455; let y = 0.22 + (i / 2) * 0.225; let on = this.open_case(i + 1); let s = this.best["" + (i + 1)] ?? 0;
        rect(x, y, 0.445, 0.21, 0.035, if on { "panel" } else { "#4a3f7ac0" }); let now = i + 1 == this.n; if now { frame(x, y, 0.445, 0.21, 0.035, 0.009, "gold"); }
        text_left("Case " + (i + 1), x + 0.025, y + 0.037, 0.036, if on { "button" } else { "off" }); if on { for k in 0..3 { sign("star", x + 0.29 + k * 0.045, y + 0.015, 0.04, 0.04, if k < s { "gold" } else { "tile2" }); } } else { draw_padlock(x + 0.4, y + 0.05, 0.06, "", false); }
        text_box(if on { crime_of(i).t } else { "Solve the case before it first" }, x + 0.02, y + 0.06, 0.405, 0.14, 0.046, if on { "ink" } else { "moon" });
    }
    rect(0.05, 0.915, 0.9, 0.41, 0.045, "glass"); text("New Mysteries", 0.5, 0.965, 0.052, "light");
    if this.open_case(2) {
        text("The same number is the same for everybody", 0.5, 1.013, 0.033, "moon"); 
        for b in this.spots() { switch b.id {
            "size 0" | "size 1" | "size 2" => { let i = parse_int(b.id.sub_string(5)); rect(b.x, b.y, b.w, b.h, 0.03, if i == this.size { "gold" } else { "tile2" }); text(size_name(i), b.x + b.w / 2.0, b.y + 0.036, 0.044, "ink"); text("about " + [5, 10, 20][i] + " min", b.x + b.w / 2.0, b.y + 0.079, 0.03, "ink"); }
            "less" | "more" => { rect(b.x, b.y, b.w, b.h, 0.03, "button"); sign("arrow", b.x + 0.03, b.y + 0.025, 0.07, 0.07, "light", if b.id == "less" { 180 } else { 0 }); }
            "type" => { rect(b.x, b.y, b.w, b.h, 0.03, "paper"); text("No. " + this.next[this.size], b.x + b.w / 2.0, b.y + 0.05, 0.056, "ink"); let s = this.best["" + (7 + (this.next[this.size] - 1) * 3 + this.size)]; text(if s == () { "Tap to type a number" } else { "Solved, with " + s + " of 3 stars" }, b.x + b.w / 2.0, b.y + 0.097, 0.026, "soft"); }
            "new" => draw_button(b, "Play", "good", true), _ => {}
        } }
    } else { text_box("Solve the first case, and the manor will make up new ones for you, for ever.", 0.1, 1.03, 0.8, 0.24, 0.048, "moon"); }
    for b in this.spots() { if b.id == "close" { draw_button(b, "Back to the Manor", "button", true); } }
}
fn draw_type() {
    plain_rect(-3, -1, 7, 4, "#171238d0"); text("Which mystery?", 0.5, 0.26, 0.075, "light"); text_box("Give a friend the same length and number, and you'll both solve the same one.", 0.1, 0.32, 0.8, 0.13, 0.042, "moon");
    rect(0.2, 0.48, 0.6, 0.13, 0.04, "paper"); text(if this.typed == "" { "" + this.next[this.size] } else { this.typed }, 0.5, 0.548, 0.085, if this.typed == "" { "off" } else { "ink" });
    for b in type_spots() { let n = b.id.sub_string(6); draw_button(b, if n == "erase" { "Erase" } else if n == "done" { "Done" } else { n }, if n == "done" { "good" } else if n == "erase" { "off" } else { "button" }, true); }
}
fn draw_end() {
    let m = this.m; draw_card(#{ title: "Case Solved!", good: true, stars: this.stars, goo: this.folk[m.who].color, mood: "joy", says: this.folk[m.who].name + ", in the " + room_name(m.where) }, this.end_buttons());
}
fn draw_how() {
    plain_rect(-3, -1, 7, 4, "#171238d0"); title_bar("How it could be worked out", "Every step follows from a clue. No guessing!");
    let from = this.page * 5;
    for i in from..min(from + 5, this.steps.len()) { let s = this.steps[i]; let y = 0.23 + (i - from) * 0.238; let c = card_of(this.m, s[0], true); rect(0.04, y, 0.92, 0.226, 0.032, "panel"); clue_pic(this.m, this.folk, c, 0.055, y + 0.028, 0.17); text_box(clue_so(this.m, this.folk, c), 0.24, y + 0.008, 0.7, 0.12, 0.038, "ink"); text_box(s[1], 0.24, y + 0.132, 0.7, 0.084, 0.036, "bad"); }
    for b in this.spots() { draw_button(b, if b.id == "close" { "Close" } else if b.id == "before" { "Back" } else { "More" }, if b.id == "close" { "off" } else { "button" }, true); }
}

fn draw() {
    let mode = this.mode;
    if mode == "turn" { this.draw_turn(); return; }
    this.draw_house();
    switch mode {
        "house" => { if !this.talking() { this.draw_hud(); } }
        "dust" => { plain_rect(-3, -1, 7, 4, "#171238b0"); this.draw_dust(); }
        "card" => this.draw_card_page(),
        "puzzle" => { this.draw_puzzle(); if this.tip != "" { tip_box(this.tip, 0.228); } }
        "ask" => { if !this.talking() { this.draw_ask(); } }
        "show" => this.draw_show(),
        "board" => this.draw_board(false),
        "name" => this.draw_board(true),
        "menu" => this.draw_menu(),
        "type" => this.draw_type(),
        "how" => this.draw_how(),
        _ => this.draw_end()
    }
    // (Somebody seen up close speaks for themselves, and only needs a bubble)
    if this.talking() && this.near > 0.4 && this.who >= 0 && this.talk[this.said][0] == this.folk[this.who].id {
        let f = this.folk[this.who]; let line = this.talk[this.said];
        rect(0.03, 1.1, 0.94, 0.33, 0.05, f.color); rect(0.042, 1.112, 0.916, 0.306, 0.04, "light"); plain_triangle(0.44, 1.055, 0.12, 0.062, f.color);
        rect(0.07, 1.058, 0.1 + f.name.len() * 0.024, 0.076, 0.036, f.color); text(f.name, 0.12 + f.name.len() * 0.012, 1.098, 0.042, "light"); text_box(line[1], 0.08, 1.14, 0.84, 0.265, 0.05, "ink");
        rect(0.75, 1.47, 0.21, 0.09, 0.045, "shade"); text("Skip", 0.855, 1.517, 0.043, "light"); for i in 0..this.talk.len() { plain_oval(0.07 + i * 0.045, 1.502, 0.025, 0.025, if i == this.said { "light" } else { "shade" }); }
        return;
    }
    this.draw_talk();
}
