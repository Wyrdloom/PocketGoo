// Goo Dungeon. The King of Gloom keeps everything he "found" in his cellar. Six small floors a day, the same for everybody,
// one turn at a time, and a lost thing at the bottom to bring back up. Practice dungeons have no end.
//
// A floor is 7 squares across and 8 deep, and a square is a whole number, row by row. `b` is the floor: `cells` (0 floor, 1 a
// wall, 2 a hole), `stair`, `things` ([square, what, how many]), and `foes`. Nothing is left to luck: each foe has a `plan` for
// what it does next, which is drawn on the floor, and after a player's turn the foes do just that, in their order. A plan is
// [what, squares]: rest, asleep, wake, step (to one square), hit (whoever is on those squares, other foes too), or charge
// (along them).
//
// Out of hearts, you wake at the stair you came in by, with the floor as it was then and a little less treasure (`arrived`).

fn theme() { #{ button: "#2f7de0", good: "#24965a", star: "#ffc83d", shade: "#161233e0", panel: "#fffdf8" } }

fn start(puzzle) {
    let game = #{
        v: 1, screen: "home", mode: "today", day: 0, level: 0, seed: 0, floor: 0, b: (), me: 0, facing: 0.0, hearts: 4, most: 4, boings: 1, whooshes: 1, berries: 1, coins: 0, total: 0, falls: 0, here: 0,
        bubble: false, gifts: [], offer: [], arrived: (), phase: "", due: 0.0, pause: 0.0, aiming: false, going: -1, next: -1, hurt: 0.0, lunge: [0, 0.0], jump: 0.0,
        says: "", says_time: 0.0, clock: 0.0, grab: (), stars: 0, turns: 0, diary: new_diary(), results: [], best_of: [], found: [], wearing: "", told: [], talk: [], said: 0, quiet: 0.0
    };
    game.tell("start");
    game
}

/* ---- Floors ---- */

fn next_of(q, d) { switch d { 0 => if q < 7 { -1 } else { q - 7 }, 1 => if q % 7 == 6 { -1 } else { q + 1 }, 2 => if q > 48 { -1 } else { q + 7 }, _ => if q % 7 == 0 { -1 } else { q - 1 } } }
fn apart(a, b) { abs(a / 7 - b / 7) + abs(a % 7 - b % 7) }
// How many steps each square is from one, around walls and holes, or 99
fn far_from(cells, q) { far_from_all(cells, [q], -1) }
// The same from the nearest of several, without going over the square `but`
fn far_from_all(cells, line, but) {
    let far = []; for i in 0..56 { far.push(99); }
    for q in line { far[q] = 0; }
    let i = 0;
    while i < line.len() {
        let at = line[i]; i += 1;
        for d in 0..4 { let n = next_of(at, d); if n >= 0 && n != but && cells[n] == 0 && far[n] == 99 { far[n] = far[at] + 1; line.push(n); } }
    }
    far
}
fn foe_kind(i) { content("foes")[i] }

// Floor `plan.number`, from 1. Each has more to it than the one before
fn make(plan) {
    let n = min(plan.number, 6); let cells = []; for i in 0..56 { cells.push(0); }
    let start = 50 + random(5); let stair = random(7);
    // Walls in small pieces, some of them the same on both sides
    let mirror = random(2) == 0;
    for i in 0..3 + random(3) {
        let q = 7 + random(42); let d = random(4);
        for k in 0..1 + random(3) {
            if q < 0 { break; }
            for w in if mirror { [q, q / 7 * 7 + 6 - q % 7] } else { [q] } { if w != stair && apart(w, start) > 1 { cells[w] = 1; } }
            q = next_of(q, d);
        }
    }
    for i in 0..[1, 2, 2, 3, 3, 3][n - 1] { let q = 7 + random(35); if cells[q] == 0 && q != stair && apart(q, start) > 2 { cells[q] = 2; } }
    // (Everything can be got to without going over the stair, which would take you down)
    let shut = cells; shut[stair] = 1; let far = far_from(shut, start); let open = []; let walls = 0; far[stair] = far_from(cells, start)[stair];
    for q in 0..56 { if cells[q] == 1 { walls += 1; } if cells[q] == 0 { if far[q] == 99 { return (); } if q != start && q != stair { open.push(q); } } }
    if far[stair] < 6 || walls < 5 || walls > 15 { return (); }
    open = shuffled(open);
    // Kinds: 0 Sulk, 1 Butts, 2 Lob, 3 Hoppet, 4 Lump, 5 Old Grumble. They keep away from where you come in
    let list = [[0, 0, 0], [0, 0, 0, [1, 2, 3][random(3)]], [0, 0, [1, 3][random(2)], 2], [0, 3, 1, 2, [0, 3][random(2)]], [0, 0, 4, [1, 2][random(2)], [1, 3][random(2)]], [5, 0, [1, 2][random(2)], 3]][n - 1];
    let foes = []; let used = [];
    for kind in list {
        let at = -1;
        for q in open {
            if used.contains(q) || far[q] < 6 || (kind == 5 && apart(q, stair) > 2) { continue; }
            let near = false; for u in used { if apart(u, q) < 2 { near = true; } }
            if !near { at = q; break; }
        }
        if at < 0 { return (); }
        used.push(at);
        foes.push(#{ id: foes.len(), kind: kind, q: at, hp: foe_kind(kind).hp, awake: false, rest: 0, plan: ["asleep", []] });
    }
    let things = []; let free = []; for q in open { if !used.contains(q) { free.push(q); } }
    let what = [["coin", 1], ["coin", 1], ["coin", 2], ["chest", 5], [["boing", "whoosh", "berry"][random(3)], 1]];
    if n > 3 { what.push(["berry", 1]); }
    for w in what { if free.len() == 0 { return (); } things.push([free.pop(), w[0], w[1]]); }
    #{ cells: cells, start: start, stair: stair, foes: foes, things: things, mark: random(1000) }
}
fn enter_floor(n) {
    this.floor = n; this.b = make_level(n, this.seed * 10 + n);
    this.me = this.b.start; this.facing = 0.0;
    for t in this.b.things { if t[1] == "coin" || t[1] == "chest" { this.total += t[2]; } }
    for f in this.b.foes { this.total += foe_kind(f.kind).coins; }
    if this.gifts.contains("bubble") { this.bubble = true; }
    this.phase = "walk"; this.due = 0.0; this.aiming = false; this.going = -1; this.next = -1; this.here = 0; this.pause = 0.0;
    this.plan_all();
    this.arrived = #{ b: this.b, coins: this.coins, boings: this.boings, whooshes: this.whooshes, berries: this.berries };
}
fn begin(mode, day, level) {
    this.mode = mode; this.day = day; this.level = level; this.seed = if mode == "today" { day } else { 200000 + level };
    this.most = 4; this.hearts = 4; this.boings = 1; this.whooshes = 1; this.berries = 1; this.coins = 0; this.total = 0; this.falls = 0; this.bubble = false; this.gifts = []; this.turns = 0; this.stars = 0; this.says_time = 0.0;
    this.enter_floor(1); this.screen = "play"; this.tell("first");
}
// Which lost thing is at the bottom
fn prize() { let all = content("lost"); all[(if this.mode == "today" { this.day * 5 + 3 } else { this.level * 5 + 1 }) % all.len()] }
fn theme_now() { content("cellars")[(this.seed + (this.floor - 1) / 2) % 5] }

/* ---- What the foes are going to do ---- */

fn foe_at(q) { for i in 0..this.b.foes.len() { if this.b.foes[i].q == q { return i; } } -1 }
// The place in the list of the foe with that id, or -1 once it's gone
fn place_of_foe(id) { for i in 0..this.b.foes.len() { if this.b.foes[i].id == id { return i; } } -1 }
fn plan_all() {
    let far = far_from(this.b.cells, this.me);
    let taken = []; for f in this.b.foes { taken.push(f.q); }
    for i in 0..this.b.foes.len() {
        let f = this.b.foes[i];
        if !f.awake {
            if far[f.q] > 5 { this.b.foes[i].plan = ["asleep", []]; continue; }
            // (Wakes, and needs a turn to see what's going on)
            this.b.foes[i].awake = true; this.b.foes[i].rest = 0; this.b.foes[i].plan = ["wake", []]; continue;
        }
        let plan = if f.rest > 0 { ["rest", []] } else { this.plan_one(f, far, taken) };
        if plan[0] == "step" { taken.push(plan[1][0]); }
        this.b.foes[i].plan = plan;
    }
}
fn plan_one(f, far, taken) {
    let me = this.me; let d = apart(f.q, me); let dr = me / 7 - f.q / 7; let dc = me % 7 - f.q % 7;
    if f.kind > 3 && max(abs(dr), abs(dc)) == 1 {
        let all = []; for r in -1..2 { for c in -1..2 { let y = f.q / 7 + r; let x = f.q % 7 + c; if (r != 0 || c != 0) && y >= 0 && y < 8 && x >= 0 && x < 7 && this.b.cells[y * 7 + x] != 1 { all.push(y * 7 + x); } } }
        return ["hit", all];
    }
    if (f.kind == 1 || f.kind == 5) && (dr == 0 || dc == 0) {
        let way = if dr < 0 { 0 } else if dc > 0 { 1 } else if dr > 0 { 2 } else { 3 };
        let all = []; let q = f.q; let sees = false;
        loop { q = next_of(q, way); if q < 0 || this.b.cells[q] == 1 { break; } all.push(q); if q == me { sees = true; } if this.b.cells[q] == 2 { break; } }
        if sees { return ["charge", all]; }
    }
    if f.kind == 2 {
        // (Up close it doesn't know what to do)
        if d < 2 { return ["rest", []]; }
        if d < 6 {
            let all = [me]; for w in if abs(dr) > abs(dc) { [1, 3] } else { [0, 2] } { let n = next_of(me, w); if n >= 0 && this.b.cells[n] != 1 { all.push(n); } }
            return ["hit", all];
        }
    } else if d == 1 && f.kind != 4 && f.kind != 5 { return ["hit", [me]]; }
    // Closer, around walls, holes, and each other. A Hoppet goes two squares at once
    let to = f.q;
    for hop in 0..if f.kind == 3 { 2 } else { 1 } {
        let best = -1; let least = far[to];
        for w in if abs(dr) > abs(dc) { [0, 2, 1, 3] } else { [1, 3, 0, 2] } {
            let n = next_of(to, w);
            if n < 0 || n == me || n == this.b.stair || this.b.cells[n] != 0 || far[n] >= least || taken.contains(n) { continue; }
            least = far[n]; best = n;
        }
        if best < 0 { break; }
        to = best;
    }
    if to == f.q { ["rest", []] } else { ["step", [to]] }
}
// Squares where something lands next turn
fn danger() { let all = []; for f in this.b.foes { if f.plan[0] == "hit" || f.plan[0] == "charge" { all += f.plan[1]; } } all }

fn pop_at(q, color, many) { this.look(); let p = on_screen(x_of(q), 0.5, z_of(q)); burst(p.x, p.y, color, many); }
// (The big ones take two hearts)
fn hurt_me(much) {
    if this.hearts <= 0 { return; }
    this.going = -1; this.next = -1;
    if this.bubble { this.bubble = false; sound("pop"); this.pop_at(this.me, "#bff0ff", 14); this.say("The bubble took that one."); return; }
    this.hearts = max(this.hearts - much, 0); this.hurt = 0.5; sound("ouch"); shake(0.35); this.pop_at(this.me, "hero", 10);
}
// Takes hearts from a foe, and true when that was its last. Its coins are yours, whoever did it
fn hurt_foe(id, much) {
    let i = this.place_of_foe(id); if i < 0 { return true; }
    this.b.foes[i].hp -= much; this.b.foes[i].awake = true;
    let f = this.b.foes[i]; this.pop_at(f.q, foe_kind(f.kind).color, 9);
    if f.hp > 0 { return false; }
    this.coins += foe_kind(f.kind).coins; this.b.foes.remove(i); sound("cheer");
    true
}
// Shoves a foe one square: into a wall or another foe it hurts, and into a hole it's gone. One that's too heavy stays
fn shove(id, r, c) {
    let i = this.place_of_foe(id);
    if i < 0 || foe_kind(this.b.foes[i].kind).heavy { return; }
    let q = this.b.foes[i].q; let y = q / 7 + r; let x = q % 7 + c; let to = y * 7 + x;
    this.b.foes[i].plan = ["rest", []];
    if y < 0 || y > 7 || x < 0 || x > 6 || this.b.cells[to] == 1 { sound("bonk"); this.hurt_foe(id, 1); return; }
    let other = this.foe_at(to);
    if other >= 0 { let who = this.b.foes[other].id; sound("bonk"); this.hurt_foe(id, 1); this.hurt_foe(who, 1); return; }
    if to == this.me { return; }
    this.b.foes[i].q = to;
    if this.b.cells[to] == 2 { sound("fall"); this.hurt_foe(id, 99); }
}

// All the foes do what they said they would
fn foes_go() {
    let ids = []; for f in this.b.foes { ids.push(f.id); }
    for id in ids {
        let i = this.place_of_foe(id); if i < 0 { continue; }
        let f = this.b.foes[i];
        switch f.plan[0] {
            "rest" => { this.b.foes[i].rest = max(f.rest - 1, 0); }
            "step" => { let to = f.plan[1][0]; if to != this.me && this.foe_at(to) < 0 { this.b.foes[i].q = to; } }
            "hit" => {
                this.b.foes[i].rest = foe_kind(f.kind).rest; sound(if f.kind == 2 { "splash" } else { "swing" });
                for q in f.plan[1] {
                    if f.kind == 2 || f.kind > 3 { this.pop_at(q, foe_kind(f.kind).color, 4); }
                    if q == this.me { this.hurt_me(if f.kind > 3 { 2 } else { 1 }); if f.kind != 2 && this.gifts.contains("prickles") { this.hurt_foe(id, 1); } }
                    else { let o = this.foe_at(q); if o >= 0 && this.b.foes[o].id != id { this.say("They got each other!"); this.hurt_foe(this.b.foes[o].id, 1); } }
                }
            }
            "charge" => {
                sound("charge"); let at = f.q; let gone = false;
                for q in f.plan[1] {
                    if q == this.me { this.hurt_me(if f.kind > 3 { 2 } else { 1 }); break; }
                    let o = this.foe_at(q); if o >= 0 { this.say("They got each other!"); this.hurt_foe(this.b.foes[o].id, 1); break; }
                    at = q; if this.b.cells[q] == 2 { gone = true; }
                }
                let k = this.place_of_foe(id); this.b.foes[k].q = at; this.b.foes[k].rest = foe_kind(f.kind).rest;
                if gone { sound("fall"); this.say(foe_kind(f.kind).name + " forgot about the hole!"); this.hurt_foe(id, 99); }
            }
            _ => {}
        }
        if this.hearts <= 0 { this.phase = "fell"; this.pause = 1.1; this.falls += 1; this.here += 1; this.going = -1; this.aiming = false; sound("sleep"); return; }
    }
    this.plan_all();
}
// Back at the last stair, with the floor as it was. From the second time there on, one of them has gone to bed
fn wake_up() {
    let a = this.arrived;
    this.b = a.b; this.coins = max(a.coins - max(a.coins / 10, 1), 0); this.boings = max(a.boings, 1); this.whooshes = max(a.whooshes, 1); this.berries = max(a.berries, 1);
    this.hearts = this.most; this.me = this.b.start; this.phase = "walk"; this.due = 0.0; this.facing = 0.0;
    if this.gifts.contains("bubble") { this.bubble = true; }
    this.say("Back at the stair. They're asleep again.");
    if this.here > 1 && this.b.foes.len() > 0 { let f = this.b.foes.remove(this.b.foes.len() - 1); this.total -= foe_kind(f.kind).coins; this.say("One of them has gone to bed."); }
    this.arrived.b = this.b; this.arrived.coins = this.coins;
    this.plan_all();
}

/* ---- Your turn ---- */

fn say(words) { this.says = words; this.says_time = 2.6; }
fn ready() { this.screen == "play" && this.phase == "walk" && !this.talking() }
fn end_turn() { this.turns += 1; this.due = 0.13; }
fn take_things() {
    for i in 0..this.b.things.len() {
        let t = this.b.things[i]; if t[0] != this.me { continue; }
        this.b.things.remove(i);
        switch t[1] {
            "coin" | "chest" => { this.coins += t[2]; sound(if t[1] == "chest" { "chest" } else { "coin" }); this.pop_at(this.me, "star", if t[1] == "chest" { 16 } else { 6 }); }
            "boing" => { this.boings += 1; sound("take"); this.say("A Boing! Jump over a square."); }
            "whoosh" => { this.whooshes += 1; sound("take"); this.say("A Whoosh! Shoves all around you."); }
            _ => { this.berries += 1; sound("take"); this.say("A berry! It gives back two hearts."); }
        }
        return;
    }
}
fn step(d) {
    this.facing = [180.0, 90.0, 0.0, 270.0][d];
    if this.aiming { return this.boing(d); }
    let n = next_of(this.me, d);
    if n < 0 || this.b.cells[n] == 1 { sound("bump"); this.going = -1; return true; }
    if this.b.cells[n] == 2 { this.say("That's a long way down."); sound("bump"); this.going = -1; return true; }
    let i = this.foe_at(n);
    if i < 0 && this.held(n) { return true; }
    if i >= 0 {
        // A hit, and a shove
        this.going = -1; this.lunge = [d, 0.16]; sound("hit");
        let id = this.b.foes[i].id;
        if !this.hurt_foe(id, if this.gifts.contains("strong") { 2 } else { 1 }) { this.shove(id, [-1, 0, 1, 0][d], [0, 1, 0, -1][d]); }
        this.end_turn(); return true;
    }
    this.me = n; sound("step"); this.take_things();
    if n == this.b.stair { this.leave(); } else { this.end_turn(); }
    true
}
// At the bottom, nobody gets to the lost thing before Old Grumble is gone
fn held(q) {
    if this.floor < 6 || q != this.b.stair || !this.grumbles() { return false; }
    this.say("Not while Old Grumble is here!"); sound("bump"); this.going = -1; true
}
fn grumbles() { for f in this.b.foes { if f.kind == 5 { return true; } } false }
fn boing(d) {
    let over = next_of(this.me, d); let to = if over < 0 { -1 } else { next_of(over, d) };
    if to < 0 || this.b.cells[to] != 0 || this.foe_at(to) >= 0 { this.say("No room to land there."); sound("bump"); return true; }
    if this.held(to) { return true; }
    this.aiming = false; this.boings -= 1; this.me = to; this.jump = 0.3; sound("boing"); this.take_things();
    if to == this.b.stair { this.leave(); } else { this.end_turn(); }
    true
}
fn whoosh() {
    if this.whooshes < 1 { return false; }
    this.whooshes -= 1; sound("whoosh"); this.aiming = false; this.going = -1; this.pop_at(this.me, "#bff0ff", 18);
    let near = []; for f in this.b.foes { let r = f.q / 7 - this.me / 7; let c = f.q % 7 - this.me % 7; if max(abs(r), abs(c)) < 2 { near.push([f.id, r, c]); } }
    for n in near {
        // (Two squares, or until something stops it. A heavy one only gets dizzy)
        for i in 0..2 { this.shove(n[0], n[1], n[2]); }
        let i = this.place_of_foe(n[0]); if i >= 0 { this.b.foes[i].plan = ["rest", []]; this.b.foes[i].rest = 2; this.b.foes[i].awake = true; }
    }
    this.end_turn(); true
}
fn eat() {
    if this.berries < 1 { return false; }
    if this.hearts >= this.most { this.say("You're as well as can be."); return true; }
    this.berries -= 1; this.hearts = min(this.hearts + 2, this.most); sound("eat"); this.pop_at(this.me, "bad", 8); true
}
// Down the stair: a gift to choose, or at the bottom, the lost thing
fn leave() {
    this.going = -1; this.next = -1; sound("stair");
    if this.floor == 6 { this.phase = "won"; this.pause = 1.5; fireworks(["star", "hero", "good", "pink"], 0.5); sound("win"); return; }
    this.phase = "gift"; this.offer = [];
    let left = []; for g in ["heart", "boings", "bubble", "whooshes", "prickles", "berries", "strong", "purse"] { if g == "heart" || !this.gifts.contains(g) { left.push(g); } }
    let n = this.seed * 13 + this.floor * 5;
    for i in 0..3 { let g = left.remove(n % left.len()); this.offer.push(g); n = n / 3 + 1; }
}
fn take_gift(i) {
    let g = this.offer[i]; this.gifts.push(g); sound("take");
    switch g { "heart" => { this.most += 1; this.hearts = this.most; } "boings" => { this.boings += 2; } "whooshes" => { this.whooshes += 2; } "berries" => { this.berries += 2; } "purse" => { this.coins += 6; this.total += 6; } _ => {} }
    this.offer = [];
    this.enter_floor(this.floor + 1);
    if this.floor == 6 { this.tell("last"); } else if this.floor == 5 { this.tell("heavy"); }
}
fn finish() {
    this.phase = "end"; this.screen = "end"; this.pause = 0.0;
    this.stars = 1 + (if this.coins * 10 >= this.total * 7 { 1 } else { 0 }) + (if this.falls == 0 { 1 } else { 0 });
    let p = this.prize(); if !this.found.contains(p) { this.found.push(p); } this.wearing = p;
    if this.mode == "today" {
        this.keep_day(this.day, if this.stars == 3 { 2 } else { 1 });
        let now = [this.day, this.stars, this.coins, this.total, this.falls]; let had = this.result_of(this.day);
        if had == () { this.results.push(now); if this.results.len() > 40 { this.results.remove(0); } }
        else if this.stars > had[1] || (this.stars == had[1] && this.coins > had[2]) {
            this.results[this.results.len() - 1] = now;
            let last = this.diary.days.len() - 1; if this.stars == 3 && this.diary.days[last][0] == this.day { this.diary.days[last][1] = 2; }
        }
    } else if this.level == this.best_of.len() + 1 { this.best_of.push(this.stars); }
}
fn result_of(day) { for r in this.results { if r[0] == day { return r; } } () }
fn playing() { this.b != () && this.phase != "end" && this.phase != "" }

// The way of one step nearer to a square that was tapped, or -1
fn walk_way(to) {
    let far = far_from(this.b.cells, to); let best = -1; let least = far[this.me]; let risky = this.danger();
    for d in 0..4 { let n = next_of(this.me, d); if n >= 0 && far[n] < least && this.foe_at(n) < 0 && !risky.contains(n) { least = far[n]; best = d; } }
    best
}
// Nobody's awake, so a longer walk can go on by itself
fn calm() { for f in this.b.foes { if f.awake { return false; } } true }

fn on_frame(seconds) {
    this.clock += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.hurt > 0.0 { this.hurt -= seconds; } if this.lunge[1] > 0.0 { this.lunge[1] -= seconds; } if this.jump > 0.0 { this.jump -= seconds; }
    if this.screen != "play" { return true; }
    if this.pause > 0.0 { this.pause -= seconds; if this.pause <= 0.0 { if this.phase == "fell" { this.wake_up(); } else if this.phase == "won" { this.finish(); } } return true; }
    if this.phase != "walk" { return true; }
    if this.due > 0.0 {
        this.due -= seconds;
        if this.due <= 0.0 { this.due = 0.0; this.foes_go(); if this.phase == "walk" && this.next >= 0 { let d = this.next; this.next = -1; this.step(d); } }
        return true;
    }
    if this.going >= 0 { let d = if this.going == this.me || !this.calm() { -1 } else { this.walk_way(this.going) }; if d < 0 { this.going = -1; } else { this.step(d); } }
    true
}
fn do_step(d) { if !this.ready() { return false; } this.going = -1; if this.due > 0.0 { this.next = d; return true; } this.step(d) }

/* ---- A demo ---- */

// A practice dungeon from its fourth floor, with a gift in hand
fn watch_start() {
    this.begin("more", 0, 30 + random(300)); this.told = ["start", "first"]; this.talk = []; this.gifts = ["strong"]; this.most = 5; this.hearts = 5; this.total = 0;
    this.enter_floor(4); this.demo_still = [0, 0];
}
fn next_press() {
    if this.screen == "end" { return if this.demo_shown == true { "next" } else { this.demo_shown = true; ["wait", 3.5] }; }
    if this.phase == "gift" { let i = 0; for g in ["bubble", "heart", "whooshes", "boings"] { if this.offer.contains(g) { i = this.offer.index_of(g); break; } } return #{ act: ["spot", "gift" + i], aim: 1.4 }; }
    if !this.ready() || this.due > 0.0 || this.pause > 0.0 { return (); }
    if !this.aiming {
        if this.most - this.hearts > 1 && this.berries > 0 { return ["spot", "berry"]; }
        // How long nothing has gone, after which it takes a hit to get on
        let left = this.b.foes.len() + this.b.things.len() + this.floor * 100;
        if left != this.demo_still[0] { this.demo_still = [left, 0]; }
        this.demo_still[1] += 1; let still = this.demo_still[1];
        this.demo_way = this.demo_choose(if this.hearts < 3 || still < 13 { 1000 } else if still < 30 { 25 } else { 5 }, still < 60);
    }
    let way = this.demo_way;
    if way == 9 { return ["spot", "whoosh"]; }
    if way == 4 { return #{ act: ["spot", "wait"], aim: 0.4, rest: 0.2 }; }
    if way > 4 && !this.aiming { return #{ act: ["spot", "boing"], aim: 0.6, rest: 0.2 }; }
    let to = next_of(this.me, way % 5); if way > 4 { to = next_of(to, way % 5); }
    this.look(); let p = on_screen(x_of(to), 0.1, z_of(to));
    #{ act: ["press", p.x, p.y], aim: if this.calm() { 0.18 } else { 0.45 }, rest: 0.15 }
}
// The best turn, from what the foes show: 0 to 3 a step, 4 to wait, 5 to 8 a Boing, and 9 the Whoosh
fn demo_choose(fear, patient) {
    let foes = []; let awake = []; let boss = []; let things = [];
    for f in this.b.foes { foes.push(f.q); if f.awake && patient { awake.push(f.q); } if f.kind == 5 { boss.push(f.q); } }
    for t in this.b.things { things.push(t[0]); }
    // First who's awake, then what lies about, then who's asleep, and then the stair
    let goal = if awake.len() > 0 { awake } else if things.len() > 0 { things } else if foes.len() > 0 && patient { foes } else if boss.len() > 0 { boss } else { [this.b.stair] };
    let last = goal[0] == this.b.stair; let far = far_from_all(this.b.cells, goal, if last { -1 } else { this.b.stair });
    if far[this.me] == 99 { far = far_from_all(this.b.cells, [this.b.stair], -1); }
    let best = 4; let most = this.demo_risk(this.me, -1, fear, patient) - 6;
    for d in 0..4 {
        let n = next_of(this.me, d); if n < 0 { continue; }
        // (Over a hole, a wall, or somebody)
        let over = next_of(n, d);
        if this.boings > 0 && over >= 0 && this.b.cells[over] == 0 && !foes.contains(over) && (last || over != this.b.stair) {
            let worth = this.demo_risk(over, -1, fear, patient) + (far[this.me] - far[over]) * 10 - 45; if worth > most { most = worth; best = d + 5; }
        }
        if this.b.cells[n] != 0 { continue; }
        let i = this.foe_at(n); let worth = 0;
        if i >= 0 {
            let f = this.b.foes[i]; let heavy = f.kind > 3; let shut = over < 0 || this.b.cells[over] == 1 || foes.contains(over);
            let gone = 2 + (if !heavy && shut { 1 } else { 0 }) >= f.hp || !heavy && over >= 0 && this.b.cells[over] == 2;
            worth = this.demo_risk(this.me, if gone || !heavy { i } else { -1 }, fear, patient) + if gone { 60 } else { 35 };
        } else { worth = this.demo_risk(n, -1, fear, patient) + (far[this.me] - far[n]) * 10 - if n == this.b.stair && !last { 500 } else { 0 }; }
        if worth > most { most = worth; best = d; }
    }
    if this.whooshes > 0 {
        let near = 0; for f in this.b.foes { if f.awake && max(abs(f.q / 7 - this.me / 7), abs(f.q % 7 - this.me % 7)) == 1 { near += 1; } }
        if near > 1 || near == 1 && most < -800 { return 9; }
    }
    best
}
// What's going to land on a square, and who'd be beside it, without the foe `but`
fn demo_risk(q, but, fear, patient) {
    let worth = 0;
    for i in 0..this.b.foes.len() {
        if i == but { continue; }
        let f = this.b.foes[i]; let heavy = f.kind > 3; let hits = f.plan[0] == "hit"; let r = abs(f.q / 7 - q / 7); let c = abs(f.q % 7 - q % 7);
        if (hits || f.plan[0] == "charge") && f.plan[1].contains(q) { worth -= fear * if heavy { 2 } else { 1 }; }
        if f.awake && !hits && if heavy { max(r, c) == 1 && f.rest < 2 && patient } else { f.plan[0] != "rest" && r + c == 1 } { worth -= 15; }
    }
    for d in 0..4 { let n = next_of(q, d); if n >= 0 && this.b.cells[n] == 0 && this.foe_at(n) < 0 { worth += 1; } }
    worth
}

/* ---- Pressing ---- */

fn end_buttons() { [["on", if this.mode == "more" { "Next one" } else { "Practice" }], ["home", "Home"]] }
fn gift_box(i) { #{ x: 0.08, y: 0.46 + i * 0.235, w: 0.84, h: 0.215 } }
fn tool_box(i, h) { #{ x: 0.035 + i * 0.235, y: h - 0.175, w: 0.225, h: 0.15 } }
fn shelf_box(i) { #{ x: 0.045 + (i % 5) * 0.184, y: 0.235 + (i / 5) * 0.205, w: 0.174, h: 0.195 } }
fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    let back = #{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" };
    switch this.screen {
        "home" => { return [#{ id: "today", x: 0.05, y: 1.17, w: 0.9, h: 0.15, label: "Today's dungeon" }, #{ id: "more", x: 0.05, y: 1.345, w: 0.44, h: 0.115, label: "Practice dungeons" }, #{ id: "shelf", x: 0.51, y: 1.345, w: 0.44, h: 0.115, label: "Lost things you found" }]; }
        "shelf" => { let all = [back]; let lost = content("lost"); for i in 0..lost.len() { if this.found.contains(lost[i]) { let b = shelf_box(i); b.id = "wear" + i; b.label = "Wear the " + worn_name(lost[i]); all.push(b); } } return all; }
        "end" => { return card_spots(this.end_buttons()); }
        _ => {}
    }
    let all = [back];
    if this.phase == "gift" { for i in 0..this.offer.len() { let b = gift_box(i); let g = content("gifts")[this.offer[i]]; b.id = "gift" + i; b.label = g[0] + ". " + g[1]; all.push(b); } }
    if this.phase == "walk" { for i in 0..4 { let b = tool_box(i, h); b.id = ["boing", "whoosh", "berry", "wait"][i]; b.label = ["Boing: jump over a square, " + this.boings + " left", "Whoosh: shove everyone around you, " + this.whooshes + " left", "Berry: two hearts back, " + this.berries + " left", "Wait a turn"][i]; all.push(b); } }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id.starts_with("gift") { this.take_gift(parse_int(id.sub_string(4))); return "fresh"; }
    if id.starts_with("wear") { let w = content("lost")[parse_int(id.sub_string(4))]; this.wearing = if this.wearing == w { "" } else { w }; sound("take"); return "keep"; }
    switch id {
        "today" => { sound("stair"); if this.mode == "today" && this.day == today() && this.playing() { this.screen = "play"; } else { this.begin("today", today(), 0); } }
        "more" => { sound("stair"); if this.mode == "more" && this.playing() { this.screen = "play"; } else { this.begin("more", 0, this.best_of.len() + 1); } }
        "on" => { sound("stair"); this.begin("more", 0, this.best_of.len() + 1); }
        "shelf" => { sound("tap"); this.screen = "shelf"; }
        "home" => { sound("tap"); if this.phase == "won" { this.finish(); } else if this.phase == "fell" { this.pause = 0.0; this.wake_up(); } this.screen = "home"; this.aiming = false; this.going = -1; }
        "boing" | "whoosh" | "berry" | "wait" => {
            if !this.ready() || this.due > 0.0 { return false; }
            switch id {
                "boing" => { if this.boings < 1 { return false; } this.aiming = !this.aiming; sound("tap"); }
                "whoosh" => { return if this.whoosh() { "keep" } else { false }; }
                "berry" => { return if this.eat() { "keep" } else { false }; }
                _ => { this.aiming = false; this.going = -1; sound("tap"); this.end_turn(); }
            }
        }
        _ => { return false; }
    }
    "keep"
}
fn on_press(x, y) { if !this.ready() { return false; } this.grab = [x, y, 0]; true }
fn on_move(x, y) {
    if !this.ready() || this.grab == () || this.grab[2] == 1 { return false; }
    let dx = x - this.grab[0]; let dy = y - this.grab[1];
    if max(abs(dx), abs(dy)) < 0.06 { return false; }
    // (One step for each slide, so nobody goes further than they meant to)
    this.grab = [x, y, 1];
    this.do_step(if abs(dx) > abs(dy) { if dx > 0.0 { 1 } else { 3 } } else if dy > 0.0 { 2 } else { 0 })
}
fn on_release(x, y) {
    let g = this.grab; this.grab = ();
    if g == () || g[2] == 1 || !this.ready() || this.due > 0.0 { return false; }
    this.look(); let p = on_ground(x, y, 0.1); if p == () { return false; }
    let c = (p.x + 3.0).round().to_int(); let r = (p.z + 3.5).round().to_int();
    if c < 0 || c > 6 || r < 0 || r > 7 { return false; }
    let q = r * 7 + c; if q == this.me { return false; }
    for d in 0..4 { let n = next_of(this.me, d); if n == q || (this.aiming && n >= 0 && next_of(n, d) == q) { return this.do_step(d); } }
    if this.aiming { this.aiming = false; return true; }
    // A foe further off says who it is
    let i = this.foe_at(q); if i >= 0 { let k = foe_kind(this.b.foes[i].kind); this.say(k.name + " " + k.does); sound("tap"); return true; }
    if this.b.cells[q] != 0 { return false; }
    let d = this.walk_way(q); if d < 0 { sound("bump"); return true; }
    this.going = q; this.step(d)
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() || this.screen == "home" { return false; }
    if key == "Escape" || key == "m" { return this.on_spot("home"); }
    if this.screen != "play" { return false; }
    if this.phase == "gift" { let i = ["1", "2", "3"].index_of(key); return if i >= 0 && i < this.offer.len() { this.on_spot("gift" + i) } else { false }; }
    if !this.ready() { return false; }
    let d = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"].index_of(key); if d < 0 { d = ["w", "d", "s", "a"].index_of(key); }
    if d >= 0 { return this.do_step(d); }
    switch key { "1" => this.on_spot("boing"), "2" => this.on_spot("whoosh"), "3" => this.on_spot("berry"), " " | "4" => this.on_spot("wait"), _ => false }
}
fn finished() { false }
fn status() {
    if this.screen != "play" || this.b == () { return ""; }
    if this.phase == "gift" { return "Choose a gift."; }
    "Floor " + this.floor + " of 6. " + counted(this.hearts, "heart") + ", " + counted(this.coins, "coin") + "." + if this.danger().contains(this.me) { " Something is about to land here!" } else { "" }
}
fn today_over() { this.screen == "end" && this.mode == "today" && this.day == today() }
fn share() {
    if this.screen != "end" || this.mode != "today" { return ""; }
    let r = this.result_of(this.day); if r == () { return ""; }
    let stars = ""; for i in 0..r[1] { stars += "⭐"; }
    "Goo Dungeon, " + date_of(this.day).name + "\n" + stars + " 🪙 " + r[2] + " of " + r[3] + (if r[4] == 0 { ", without a fall" } else { "" }) + "\n🔥 " + this.streak_words()
}

/* ---- Drawing ---- */

fn x_of(q) { (q % 7) - 3.0 }
fn z_of(q) { (q / 7) - 3.5 }
fn look() { camera(0, 12.6, 8.4, 0, 0, 0.42, 34); }
fn small_models() {
    if model("coin") { solid_can(#{ y: 0.24, w: 0.4, h: 0.1, tilt: 90, round: 0.04, color: "star" }); solid_can(#{ y: 0.24, z: 0.03, w: 0.27, h: 0.1, tilt: 90, round: 0.03, color: "#ffe08a" }); end_model(); }
    // (A chest left ajar, so what's in it shows from above)
    if model("chest") { draw_chest(0, 0, 0, 0.74, 0.55, "#d14d8c", "star"); draw_hoard(0, 0.24, 0.02, 0.5); draw_lock(0, 0.26, 0.28, 0.2); end_model(); }
    if model("boing") {
        // A steel coil that winds up between a bolted plate and a pad
        put_can(0, 0.04, 0, 0.5, 0.08, "#5a6aa8"); for i in 0..4 { let a = i * 1.571 + 0.785; put_ball(sin(a) * 0.2, 0.085, cos(a) * 0.2, 0.06, "#ffffff"); }
        for i in 0..30 { let a = i * 0.6283; solid_block(#{ x: sin(a) * 0.15, y: 0.1 + i * 0.0105, z: cos(a) * 0.15, w: 0.115, h: 0.055, d: 0.055, round: 0.025, turn: a.to_degrees(), roll: -7, color: if i % 10 < 5 { "#dff6ff" } else { "#7fe0ff" } }); }
        put_can(0, 0.45, 0, 0.42, 0.07, "#1f86c0"); solid_can(#{ y: 0.5, w: 0.46, h: 0.08, round: 0.035, color: "#2fb4e8" }); for r in [-1, 1] { solid_block(#{ x: r * 0.05, y: 0.545, z: 0.02, w: 0.16, h: 0.02, d: 0.06, turn: r * 45, round: 0.008, color: "#ffffff" }); } end_model();
    }
    if model("whoosh") { for i in 0..3 { let a = i * 2.094; solid_ball(#{ x: sin(a) * 0.14, y: 0.26, z: cos(a) * 0.14, size: 0.3, color: "#e8f6ff" }); solid_ball(#{ x: sin(a + 0.8) * 0.26, y: 0.24, z: cos(a + 0.8) * 0.26, size: 0.17, color: "#a8d8ff" }); } end_model(); }
    if model("berry") { solid_ball(#{ y: 0.24, w: 0.4, h: 0.42, d: 0.4, color: "bad" }); for i in 0..5 { let a = i * 1.257; solid_ball(#{ x: sin(a) * 0.11, y: 0.45, z: cos(a) * 0.11, w: 0.2, h: 0.06, d: 0.1, turn: a * 57.3 - 90, color: "#58c06a" }); } end_model(); }
}
fn torch(x, y, z) { solid_can(#{ x: x, y: y, z: z, w: 0.12, h: 0.42, top: 1.5, round: 0.03, color: "#5a4a70" }); draw_flames(x, y + 0.2, z, 0.34); }
fn make_floor(b, t, last) {
    solid_block(#{ x: 0, y: -2.4, z: 0, w: 40, h: 0.4, d: 40, color: t.dark });
    for q in 0..56 {
        let k = b.cells[q]; let x = x_of(q); let z = z_of(q); let l = luck(b.mark + q); let tile = t.tile[(q / 7 + q % 7) % 2];
        if q == b.stair {
            // Steps going down (drawn flat, since the dark swallows what's lower), or the shelf at the bottom
            if last { solid_block(#{ x: x, y: -0.3, z: z, w: 0.98, h: 0.6, d: 0.98, round: 0.06, color: "star" }); solid_can(#{ x: x, y: 0.05, z: z, w: 0.8, h: 0.16, round: 0.05, color: "#b06fe8" }); }
            else { for i in 0..4 { solid_block(#{ x: x, y: 0.0 - i * 0.012, z: z + 0.35 - i * 0.235, w: 0.9, h: 0.06, d: 0.2, round: 0.02, color: ["#fff0b8", "#f8cc68", "#c98a3a", "#8a5a30"][i], look: "glow" }); } for e in [-1, 1] { solid_block(#{ x: x + e * 0.47, y: 0.0, z: z, w: 0.07, h: 0.09, d: 1.0, round: 0.03, color: "star", look: "glow" }); } solid_block(#{ x: x, y: 0.0, z: z - 0.47, w: 1.0, h: 0.09, d: 0.07, round: 0.03, color: "star", look: "glow" }); }
            continue;
        }
        if k == 2 {
            solid_block(#{ x: x, y: -1.3, z: z, w: 1.0, h: 0.1, d: 1.0, color: mix(t.dark, "#000000", 0.5) }); solid_block(#{ x: x, y: -0.5, z: z - 0.47, w: 1.0, h: 0.9, d: 0.06, color: mix(t.tile[0], t.dark, 0.45) });
            for s in [-1, 1] { solid_block(#{ x: x + s * 0.47, y: -0.5, z: z, w: 0.06, h: 0.9, d: 1.0, color: mix(t.tile[0], t.dark, 0.6) }); }
            continue;
        }
        solid_block(#{ x: x, y: -0.3, z: z, w: 0.98, h: 0.6, d: 0.98, round: 0.06, color: mix(tile, "#ffffff", l * 0.06) });
        if k == 1 {
            solid_block(#{ x: x, y: 0.24, z: z, w: 0.98, h: 0.52, d: 0.98, round: 0.09, color: mix(t.wall, "#ffffff", l * 0.1), look: "stone" });
            solid_block(#{ x: x, y: 0.5, z: z, w: 1.0, h: 0.14, d: 1.0, round: 0.06, color: t.top });
            if l > 0.6 { solid_ball(#{ x: x + 0.2 - l * 0.3, y: 0.57, z: z + 0.15, w: 0.4, h: 0.16, d: 0.34, color: t.moss }); }
        } else if l > 0.86 { solid_ball(#{ x: x - 0.33, y: 0.02, z: z - 0.32, w: 0.26, h: 0.1, d: 0.2, color: t.moss }); }
    }
    // The walls around it, low in front so nothing's hidden
    for i in 0..9 { let x = i - 4.0; solid_block(#{ x: x, y: 0.55, z: -4.5, w: 0.98, h: 2.0, d: 0.96, round: 0.08, color: mix(t.wall, "#ffffff", luck(i) * 0.1), look: "stone" }); solid_block(#{ x: x, y: 1.6, z: -4.5, w: 1.0, h: 0.16, d: 1.0, round: 0.06, color: t.top }); }
    for s in [-1, 1] { for i in 0..9 { let z = i - 3.5; solid_block(#{ x: s * 4.0, y: 0.1, z: z, w: 0.96, h: 1.0, d: 0.98, round: 0.08, color: mix(t.wall, "#ffffff", luck(i + 20) * 0.1), look: "stone" }); solid_block(#{ x: s * 4.0, y: 0.62, z: z, w: 1.0, h: 0.14, d: 1.0, round: 0.06, color: t.top }); } }
    for i in 0..7 { solid_block(#{ x: i - 3.0, y: -0.3, z: 4.5, w: 0.98, h: 0.62, d: 0.9, round: 0.08, color: t.top }); }
    for x in [-2.5, 0.0, 2.5] { torch(x, 0.95, -3.9); }
}
fn draw_floor() {
    let t = this.theme_now(); let stair = this.b.stair; small_models();
    sky(t.dark, t.dark); sunlight(-0.35, 0.8, 0.5, 0.75);
    let name = "floor " + this.seed + " " + this.floor;
    if model(name) { make_floor(this.b, t, this.floor == 6); end_model(); }
    solid_model(name, #{});
    // What's coming: red squares with a cross
    let risky = []; for q in this.danger() { if !risky.contains(q) { risky.push(q); } }
    let beat = 0.5 + wave(4.0, 0) * 0.5;
    if this.phase == "walk" { for q in risky { let x = x_of(q); let z = z_of(q); solid_block(#{ x: x, y: 0.02, z: z, w: 0.92, h: 0.05, d: 0.92, round: 0.02, color: mix("#ff3f5f", "#ff8a7a", beat), look: "glow" }); for s in [-1, 1] { solid_block(#{ x: x, y: 0.05, z: z, w: 0.62, h: 0.03, d: 0.12, turn: s * 45, round: 0.01, color: "#7a1030" }); } } }
    for g in this.b.things { let still = g[1] == "chest"; solid_model(g[1], #{ x: x_of(g[0]), y: 0.02 + if still { 0.0 } else { abs(wave(2.0, g[0])) * 0.08 }, z: z_of(g[0]), turn: if still { 0.0 } else { this.clock * 70.0 }, size: if g[1] == "coin" && g[2] > 1 { 1.35 } else { 1.0 } }); }
    if this.floor == 6 && (this.phase == "walk" || this.phase == "fell") { solid_goo(#{ name: "prize", x: x_of(stair), y: 0.2 + wave(1.5, 0) * 0.05, z: z_of(stair), size: 0.62, color: "#ffffff", clear: 1.0, wears: [this.prize()], mood: "none", loose: 0 }); }
    if this.floor < 6 && this.phase == "walk" {
        // This way down
        let up = 0.55 + wave(2.5, 0) * 0.09;
        solid_can(#{ x: x_of(stair), y: up, z: z_of(stair), w: 0.06, h: 0.24, top: 7.0, color: "star", look: "glow" }); solid_block(#{ x: x_of(stair), y: up + 0.22, z: z_of(stair), w: 0.17, h: 0.24, d: 0.17, round: 0.03, color: "star", look: "glow" });
    }
    for f in this.b.foes { this.draw_foe(f); }
    let x = glide("me x", x_of(this.me)); let z = glide("me z", z_of(this.me)); let y = 0.0;
    if this.jump > 0.0 { y = sin(this.jump / 0.3 * 3.1416) * 1.1; }
    if this.lunge[1] > 0.0 { let much = sin(this.lunge[1] / 0.16 * 3.1416) * 0.45; x += [0, 1, 0, -1][this.lunge[0]] * much; z += [-1, 0, 1, 0][this.lunge[0]] * much; }
    let won = this.phase == "won" || this.phase == "end";
    solid_goo(#{ name: "you", x: x, y: y, z: z, size: 0.84, color: "hero", wears: if won { [this.prize()] } else if this.wearing != "" { [this.wearing] } else { [] }, turn: if won { 0.0 } else { turning(this.facing) }, mood: if this.phase == "fell" { "asleep" } else if won { "joy" } else if this.hurt > 0.0 { "dizzy" } else if risky.contains(this.me) { "surprised" } else { "happy" } });
    if this.bubble { solid_ball(#{ x: x, y: y + 0.42, z: z, size: 1.12, color: fade("#bff0ff", 0.13) }); }
    dark(#{ color: t.dark, much: 0.62, x: 0, z: 0, wide: 14, deep: 14, lamps: [[x, z, 4.6, "#ffe6b8"], [-2.5, -3.5, 3.4, "#ffb060"], [0.0, -3.5, 3.4, "#ffb060"], [2.5, -3.5, 3.4, "#ffb060"], [x_of(stair), z_of(stair), 2.6, "#fff0b0"], [-3.4, 2.5, 3.4, t.lamp], [3.4, 1.0, 3.4, t.lamp]] });
}
fn draw_foe(f) {
    let k = foe_kind(f.kind); let name = "foe" + this.floor + "." + f.id; let x = glide(name + "x", x_of(f.q)); let z = glide(name + "z", z_of(f.q));
    let what = f.plan[0]; let face = atan(x_of(this.me) - x, z_of(this.me) - z) * 57.2958;
    solid_goo(#{ name: name, x: x, y: 0.0, z: z, size: k.size, color: k.color, wears: k.wears, marks: k.marks, mark: k.mark, eyes: k.eyes, turn: if what == "asleep" { 0.0 } else { limit(face, -80.0, 80.0) }, mood: switch what { "asleep" => "asleep", "rest" => if f.rest > 0 { "dizzy" } else { "worried" }, "wake" => "surprised", "step" => "sad", _ => "angry" } });
    if this.phase != "walk" || this.talking() { return; }
    // Where it's going
    if what == "step" {
        let dx = x_of(f.plan[1][0]) - x_of(f.q); let dz = z_of(f.plan[1][0]) - z_of(f.q); let long = max(sqrt(dx * dx + dz * dz), 0.01); dx /= long; dz /= long;
        let turn = atan(dx, dz) * 57.2958; let far = k.size * 0.5 + 0.14;
        for s in [-1, 1] { solid_block(#{ x: x_of(f.q) + dx * far + dz * s * 0.1, y: 0.05, z: z_of(f.q) + dz * far - dx * s * 0.1, w: 0.1, h: 0.05, d: 0.3, turn: turn - s * 45, round: 0.02, color: "#fff2c0", look: "glow" }); }
    }
    let p = on_screen(x, k.size + if k.heavy { 1.05 } else if k.wears.len() > 0 { 0.6 } else { 0.35 }, z);
    if what == "asleep" { let up = (this.clock * 0.4 + f.id * 0.3) % 1.0; text("z", p.x + 0.03 + up * 0.02, p.y - up * 0.03, 0.032 + up * 0.012, fade("#ffffff", 1.0 - up * 0.8)); }
    else if what == "wake" { text("!", p.x, p.y - 0.01, 0.07, "star"); }
    if k.hp > 1 { let w = 0.034; for i in 0..k.hp { sign("heart", p.x + (i - k.hp / 2.0) * w, p.y + 0.012, w, w, if i < f.hp { "bad" } else { "#3a3560" }); } }
}
fn turning(to) { let a = glide("face x", sin(to / 57.2958)); let b = glide("face z", cos(to / 57.2958)); if abs(a) + abs(b) < 0.05 { to } else { atan(a, b) * 57.2958 } }

fn draw() {
    switch this.screen { "home" => this.draw_home(), "shelf" => this.draw_shelf(), "end" => this.draw_end(), _ => this.draw_play() }
    this.draw_talk();
}
fn draw_back_button() { rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("shade")); plain_sign("arrow", 0.058, 0.058, 0.064, 0.064, "light", 180); }
fn draw_play() {
    let h = view_height();
    this.look(); this.draw_floor();
    if this.talking() { return; }
    draw_back_button();
    rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade"));
    text_left(if this.mode == "today" { date_of(this.day).name } else { "Practice " + this.level }, 0.2, 0.063, 0.034, "star");
    text_left("Floor " + this.floor + " of 6", 0.2, 0.112, 0.043, "light");
    let w = min(0.05, 0.27 / this.most); for i in 0..this.most { sign("heart", 0.475 + i * w, 0.065, w * 0.95, w * 0.95, if i < this.hearts { "bad" } else { "#4a4270" }); }
    plain_oval(0.785, 0.062, 0.055, 0.055, "star"); text("" + this.coins, 0.895, 0.092, 0.05, "light");
    if this.phase == "gift" { this.draw_gifts(); return; }
    if this.phase == "fell" { plain_rect(-1.6, -0.6, 4.2, h + 1.2, fade("#161233", limit(1.2 - this.pause, 0.0, 0.8))); text("Oof! A little nap…", 0.5, 0.75, 0.075, "light"); return; }
    if this.phase == "won" { let words = "The " + worn_name(this.prize()).to_lower() + "!"; rect(0.08, 0.215, 0.84, 0.17, 0.07, paint("shade")); text(words, 0.5, 0.302, fits(words, 0.74, 0.085), "star"); return; }
    let many = [this.boings, this.whooshes, this.berries, -1];
    for i in 0..4 {
        let b = tool_box(i, h); let off = many[i] == 0 || (i == 2 && this.hearts >= this.most); let x = b.x + b.w / 2.0;
        rect(b.x, b.y, b.w, b.h, 0.04, if i == 0 && this.aiming { "#24965a" } else if off { "#4a4270" } else { ["#2f8bd8", "#6d5bd0", "#d8436a", "#3f3a68"][i] });
        switch i {
            0 => { for k in 0..3 { rect(x - 0.03, b.y + 0.066 - k * 0.016, 0.06, 0.011, 0.005, "light"); } plain_sign("arrow", x - 0.018, b.y + 0.006, 0.036, 0.026, "light", -90); }
            1 => sign("cloud", x - 0.04, b.y + 0.015, 0.08, 0.062, "light"),
            2 => sign("heart", x - 0.033, b.y + 0.015, 0.066, 0.062, "light"),
            _ => { plain_oval(x - 0.03, b.y + 0.017, 0.06, 0.06, "light"); line(x, b.y + 0.047, x, b.y + 0.028, 0.008, "#3f3a68"); line(x, b.y + 0.047, x + 0.014, b.y + 0.054, 0.008, "#3f3a68"); }
        }
        text(["Boing", "Whoosh", "Berry", "Wait"][i], x, b.y + 0.115, 0.04, if off { "#b9b4d4" } else { "light" });
        if many[i] >= 0 { plain_oval(b.x + b.w - 0.052, b.y - 0.012, 0.062, 0.062, "light"); text("" + many[i], b.x + b.w - 0.021, b.y + 0.02, 0.042, "ink"); }
    }
    if this.aiming { hint("Which way? Slide or tap", h - 0.225); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.225); }
    else if this.turns < 3 && this.floor == 1 { hint("Slide a finger to walk", h - 0.225); }
    else if this.floor == 1 && this.results.len() + this.best_of.len() == 0 && this.b.foes.some(|f| f.awake) { hint("Walk into one to hit it", h - 0.225); }
}
fn draw_gifts() {
    plain_rect(-1.6, 0.165, 4.2, 1.8, "#161233b0");
    text("Down you go!", 0.5, 0.26, 0.085, "star"); text("" + this.coins + " of " + this.total + " coins. Choose one to take along.", 0.5, 0.36, 0.045, "light");
    for i in 0..this.offer.len() {
        let b = gift_box(i); let g = content("gifts")[this.offer[i]];
        rect(b.x, b.y, b.w, b.h, 0.05, "#fffdf8"); rect(b.x + 0.02, b.y + 0.0225, 0.17, 0.17, 0.04, g[2]); sign(g[3], b.x + 0.055, b.y + 0.0575, 0.1, 0.1, "light");
        text_left(g[0], b.x + 0.22, b.y + 0.065, 0.058, "ink"); text_left(g[1], b.x + 0.22, b.y + 0.135, fits(g[1], 0.58, 0.042), "#5a5078");
    }
}
fn draw_home() {
    camera(0, 3.4, 11.5, 0, 1.5, 0, 31); let t = content("cellars")[today() % 5]; small_models();
    sky(t.dark, t.dark); sunlight(-0.35, 0.8, 0.6, 0.8);
    if model("cellar" + t.name) {
        solid_block(#{ x: 0, y: -0.5, z: 2, w: 30, h: 1, d: 9.4, color: t.tile[0], look: "stone" });
        for r in 0..8 { for i in 0..13 { let x = -9.0 + i * 1.5 + (r % 2) * 0.75; if abs(x) < 2.2 && r < 5 { continue; } solid_block(#{ x: x, y: 0.4 + r * 0.8, z: -3.2, w: 1.46, h: 0.76, d: 1.0, round: 0.1, color: mix(t.wall, "#ffffff", luck(r * 13 + i) * 0.14) }); } }
        // The way down, under an arch
        for i in 0..9 { let a = (i - 4) * 0.37; solid_block(#{ x: sin(a) * 2.15, y: 1.75 + cos(a) * 2.15, z: -2.75, w: 0.86, h: 0.7, d: 0.6, roll: a * -57.3, round: 0.1, color: t.top }); }
        for s in [-1, 1] { for i in 0..2 { solid_block(#{ x: s * 2.15, y: 0.45 + i * 0.85, z: -2.75, w: 0.7, h: 0.82, d: 0.6, round: 0.1, color: t.top }); } torch(s * 3.35, 2.2, -2.45); }
        solid_block(#{ x: 0, y: 1.6, z: -5.2, w: 5.6, h: 6, d: 0.3, color: "#ffcf7a", look: "glow" });
        for i in 0..4 { solid_block(#{ x: 0, y: -0.2 - i * 0.28, z: -2.9 - i * 0.45, w: 3.6, h: 0.3, d: 0.5, round: 0.05, color: mix(t.tile[1], "#ffe9a8", 0.2 + i * 0.15) }); }
        // What he "found"
        for i in 0..7 { solid_model(["chest", "coin", "chest", "berry", "coin", "boing", "coin"][i], #{ x: [-4.4, -3.5, 4.3, 3.4, -4.9, 4.9, 3.9][i], y: 0, z: [-0.9, -1.6, -0.8, -1.7, 0.4, 0.6, 0.6][i], turn: i * 40 - 60, size: 1.7 }); }
        end_model();
    }
    solid_model("cellar" + t.name, #{});
    let r = this.result_of(today());
    solid_goo(#{ name: "you", x: -0.2, y: 0, z: 0.8, size: 1.7, color: "hero", wears: if this.wearing != "" { [this.wearing] } else { [] }, mood: if r != () { "joy" } else { "happy" } });
    solid_goo(#{ name: "snuffle", x: 1.75, y: 0, z: 1.1, size: 1.05, color: "snuffle", wears: ["helmet"], turn: -20, mood: "happy", glow: 0.2 });
    solid_goo(#{ name: "king", x: -2.1, y: 0, z: -0.6, size: 1.35, color: "king", wears: ["crown", "cape"], turn: 20, mood: if r != () { "sad" } else { "angry" } });
    dark(#{ color: t.dark, much: 0.45, x: 0, z: 0, wide: 20, deep: 12, lamps: [[0.0, 0.8, 5.0, "#ffe6b8"], [-3.3, -1.8, 4.0, "#ffb060"], [3.3, -1.8, 4.0, "#ffb060"]] });
    if this.talking() { return; }
    this.draw_streak(0.03, "hero");
    let on = this.playing();
    for s in this.spots() {
        switch s.id {
            "today" => draw_today(s, if on && this.mode == "today" && this.day == today() { "Go on, floor " + this.floor } else if r != () { "Go down again" } else { "Today's dungeon" }, r != ()),
            "more" => draw_button(s, if on && this.mode == "more" { "Go on practicing" } else { "Practice " + (this.best_of.len() + 1) }, "#6d5bd0", true),
            _ => draw_button(s, "Found " + this.found.len() + " of " + content("lost").len(), "#6d5bd0", true)
        }
    }
}
fn draw_shelf() {
    let t = content("cellars")[today() % 5];
    plain_rect(-2.0, -0.6, 5.0, 3.2, mix(t.dark, t.wall, 0.35));
    draw_back_button(); rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade")); text("Lost things, found", 0.57, 0.092, 0.052, "light");
    text(if this.found.len() == 0 { "There's one at the bottom of each dungeon." } else { "Tap one to wear it." }, 0.5, 0.195, 0.042, "light");
    let lost = content("lost");
    for i in 0..lost.len() {
        let b = shelf_box(i); let got = this.found.contains(lost[i]);
        rect(b.x, b.y, b.w, b.h, 0.035, if this.wearing == lost[i] { "star" } else if got { "#fffdf8" } else { "#ffffff22" });
        if got { worn_picture(lost[i], b.x + 0.027, b.y + 0.02, 0.12, ""); let n = worn_name(lost[i]); text(n, b.x + b.w / 2.0, b.y + 0.168, fits(n, 0.16, 0.032), "ink"); }
        else { text("?", b.x + b.w / 2.0, b.y + 0.1, 0.08, "#ffffff66"); }
    }
}
// A small picture of something to wear, on a flat goo in a box `size` wide
fn wear_flat(w, x, y, size) {
    let at = switch w { "flower" => [0.68, 0.48, 0.36], "scarf" | "bow_tie" => [0.3, 0.7, 0.4], "glasses" | "sunglasses" | "monocle" => [0.22, 0.27, 0.56], "moustache" => [0.31, 0.5, 0.38], "headphones" => [0.1, 0.02, 0.8], _ => [0.25, -0.2, 0.5] };
    worn_picture(w, x + size * at[0], y + size * at[1], size * at[2], "");
}
// What was found, and what the next star takes
fn how_done() {
    let need = (this.total * 7 + 9) / 10; let got = "" + this.coins + " of " + this.total + " coins";
    if this.coins < need { got + ". " + need + " make a star" } else if this.falls > 0 { got + ". No naps make a star" } else { got + ", without a fall" }
}
fn draw_end() {
    this.look(); this.draw_floor();
    draw_card(#{ title: worn_name(this.prize()) + "!", good: true, stars: this.stars, says: this.how_done(), goo: "hero", mood: "joy" }, this.end_buttons());
    wear_flat(this.prize(), 0.145, card_top() + 0.171, 0.22);
}
