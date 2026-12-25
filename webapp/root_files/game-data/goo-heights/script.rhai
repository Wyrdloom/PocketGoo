// Goo Heights: a tower cut open from the side, whose goos live, work, and wait for lifts.
//
// `rooms` has three for each floor from the ground up, so room i is on floor i / 3. Each is #{ k: what it is ("" for empty),
// c: its cheer, q: where each goo that belongs there is (0 in it, 1 out of the tower, 2 on the way), g: its guests, shut: how
// many days it's closed, why: what bothers it, got: coins it brought today, look, fresh: nobody has moved in yet }. The ground floor is all lobby.
// `goos` are only those on their way, never more than setting("crowd"). Whoever stays in a room is just a number in it.
// `due` is who wants to go where, and when: they set off as soon as the crowd has room for them.
// Each of the two `lifts` is #{ own, hi (its top floor), y, dir, wait, fast, big, rush, rest, stuck }.
//
// Money and earning while away are the shared parts (say_so, spend, welcome_back, take_away).

/* ---- Where things are, in the scene's own measure ---- */

fn tall() { 2.2 }
fn wide() { 12.3 }
fn slot_x(s) { -4.45 + s * 3.9 }
fn lift_x(l) { -2.5 + l * 3.9 }
fn outside_x() { -7.4 }
// The stairs go up to the right on one floor and to the left on the next
// Whatever is open closes when somebody comes back to coins to collect
fn came_back() { this.sheet = ""; }
fn stair_x(y) { let f = y.to_int(); let part = y - f; if f % 2 == 0 { 4.98 + part * 0.66 } else { 5.64 - part * 0.66 } }
fn seat_x(i, n) { slot_x(i % 3) + [-0.72, 0.62, 0.0, 1.0, -0.3, 0.32][n % 6] }

// Where a place in the scene is on the screen, near the front of the rooms
fn screen_x(x) { 0.5 + x / wide() }
fn screen_y(y) { 0.8 - ((y - this.look) * 0.982 - 0.05) / wide() }
fn top_of() { this.floors * tall() + tall() }

/* ---- The start ---- */

fn a_room(k, look) { #{ k: k, c: 70.0, q: [], g: [], shut: 0, why: "", got: 0, look: look, fresh: false } }
fn a_lift() { #{ own: false, hi: 0, y: 0.0, dir: 0, wait: 0.0, fast: 0, big: 0, rush: 0.0, rest: 0.0, stuck: 0.0 } }

fn start(puzzle) {
    let game = #{
        rooms: [], floors: 1, coins: setting("coins"), lifts: [a_lift(), a_lift()], goos: [], due: [], ids: 0,
        t: 7.5, day: 1, hour: 7, star: 0, goal: 0, dome: false, earned: 0, avg: 0.0, last_day: 0, visits: 0, last_visits: 0,
        look: 6.6, speed: 0.0, aim: (), from: (), sheet: "", pick: -1, cur: [0, 1], keys: false, fast: false, tick: 0.0, time: 0.0,
        note: "", note_time: 0.0, away: (), given: false, deal: 1.0, caller: (), met: [], owed: [], call_in: 40.0, last_call: -1,
        talk: [], said: 0, quiet: 0.0, told: [], stick: (), pull: [0.0, 0.0], last_seen: ()
    };
    for s in 0..3 { game.rooms.push(a_room("lobby", s)); }
    for s in 0..3 { game.rooms.push(a_room("", s)); }
    game.put_room(4, "home");
    game.rooms[4].q = [0, 0];
    game.rooms[4].fresh = false;
    game.tell("start");
    game
}

fn theme() { #{ button: "button", panel: "panel", ink: "ink", star: "gold", shade: "shade" } }

/* ---- Money ---- */

fn cost_of(k) {
    let n = 0;
    for r in this.rooms { if r.k == k { n += 1; } }
    if k == "home" { n = max(n - 1, 0); }
    let cost = content(k).cost * (1.0 + n * 0.12);
    (cost / 5.0).round().to_int() * 5
}
// (`deal` is 0.5 when somebody brought bricks for the next one)
fn floor_cost() { let n = this.floors; ((35.0 + n * 14.0 + n * n * 11.0) * (this.deal ?? 1.0) / 5.0).round().to_int() * 5 }
fn most_floors() { let all = content("heights"); all[min(this.star, all.len() - 1)] }
fn dome_cost() { 15000 }

fn pay(i, coins) {
    this.coins += coins;
    this.earned += coins;
    this.rooms[i].got += coins;
    let y = this.screen_y((i / 3) * tall() + 1.3);
    if y > 0.25 && y < 1.4 { rise("+" + coins, screen_x(slot_x(i % 3)), y, 0.042, "gold"); }
}
/* ---- Rooms ---- */

fn put_room(i, k) {
    let about = content(k);
    let room = a_room(k, this.rooms[i].look);
    this.ids += 1;
    room.look = this.ids;
    room.fresh = about.folks > 0;
    let fits = this.fit(i, k);
    room.c = limit(fits.n + 4.0, 40.0, 85.0);
    // (New tenants come in by the door, like everyone)
    for n in 0..about.folks { room.q.push(1); }
    this.rooms[i] = room;
    if about.sort == "live" { for n in 0..about.folks { this.due.push([this.t + 0.05 + n * 0.12, i, n, -1, i]); } }
}

// How well a kind of room goes in a place, from 0 to 100, and what's good or bad about it
fn fit(i, k) {
    let about = content(k);
    let n = 66.0;
    let why = "";
    let good = "";
    let f = i / 3;
    let near = [];
    if i % 3 > 0 { near.push(i - 1); }
    if i % 3 < 2 { near.push(i + 1); }
    if f > 1 { near.push(i - 3); }
    if i + 3 < this.rooms.len() { near.push(i + 3); }
    let gardens = 0;
    for j in near {
        let other = this.rooms[j].k;
        if other == "" || other == "lobby" { continue; }
        if other == "garden" { gardens += 1; }
        if other == "cafe" && about.cold == true { n -= 22.0; why = "Too warm by the café"; }
        else if about.quiet == true && (other == "cafe" || other == "cinema") { n -= 17.0; why = "Too loud by the " + content(other).name.to_lower(); }
    }
    if k == "garden" {
        // Its good is what it does for the rooms around it
        let helped = 0;
        for j in near { if this.rooms[j].k != "" && this.rooms[j].k != "lobby" { helped += 1; } }
        n = 56.0 + helped * 9.0;
        if helped > 0 { good = "Cheers up " + helped + if helped == 1 { " room" } else { " rooms" }; }
    } else if gardens > 0 { n += 13.0 * min(gardens, 2); good = "Loves the garden"; }
    if about.loud == true {
        for j in near { let other = this.rooms[j].k; if other != "" && other != "lobby" && content(other).quiet == true { n -= 6.0; why = "Its noise bothers a neighbor"; } }
    }
    if about.high != () { if f < about.high { n = 20.0; why = "Too low for a king"; } else { good = "What a view!"; } }
    #{ n: limit(n, 0.0, 100.0), why: why, good: good }
}

fn cheer_up(i, much, why) {
    if i < 3 || i >= this.rooms.len() || this.rooms[i].k == "" { return; }
    this.rooms[i].c = limit(this.rooms[i].c + much, 0.0, 100.0);
    if much < -2.0 { this.rooms[i].why = why; }
}

fn people() { let n = 0; for r in this.rooms { if r.shut == 0 { n += r.q.len(); } } n }
fn cheer() {
    let n = 0;
    let all = 0.0;
    for r in this.rooms { if r.k != "" && r.k != "lobby" { n += 1; all += r.c; } }
    if n == 0 { 70 } else { (all / n).round().to_int() }
}

fn clear_room(i) {
    // Whoever belongs to it or is in it goes home, and part of its price comes back
    let k = this.rooms[i].k;
    this.coins += (this.cost_of(k) * 0.6).to_int();
    for g in this.rooms[i].g { this.leave(i, g.h, g.n, g.wr); }
    for n in 0..this.rooms[i].q.len() { if this.rooms[i].q[n] == 0 { this.leave(i, -1, this.rooms[i].look * 3 + n, ""); } }
    let left = [];
    for d in this.due { if d[1] != i && d[4] != i { left.push(d); } }
    this.due = left;
    for g in 0..this.goos.len() { if this.goos[g].h == i { this.goos[g].h = -1; if this.goos[g].to == i { this.goos[g].to = -1; } } }
    // (Residents who were visiting somewhere are nobody's now)
    for j in 3..this.rooms.len() { for g in 0..this.rooms[j].g.len() { if this.rooms[j].g[g].h == i { this.rooms[j].g[g].h = -1; } } }
    this.rooms[i] = a_room("", i);
}
fn leave(i, h, n, wr) { if this.goos.len() < setting("crowd") + 8 { this.set_off(h, n, i, if h >= 0 { h } else { -1 }, 0.0, wr); } else if h >= 0 && this.rooms[h].q.len() > n { this.rooms[h].q[n] = 0; } }

/* ---- The crowd ---- */

fn set_off(h, n, from, to, stay, wr) {
    this.ids += 1;
    let out = from < 0;
    this.goos.push(#{
        id: this.ids, h: h, n: n, to: to, f: if out { 0 } else { from / 3 }, x: if out { outside_x() - random() * 0.8 } else { seat_x(from, n) }, y: if out { 0.0 } else { from / 3 * 1.0 },
        z: if out { 0.6 } else { -0.2 }, st: "walk", nx: "", tx: 0.0, l: -1, w: 0.0, up: 0, climbed: 0, stay: stay, wr: wr, v: 1.75 + random() * 0.5
    });
    this.plan(this.goos.len() - 1);
}

fn plan(i) {
    let g = this.goos[i];
    let floor = if g.to < 0 { 0 } else { g.to / 3 };
    g.st = "walk";
    g.l = -1;
    if g.f == floor {
        g.nx = "in";
        g.tx = if g.to < 0 { outside_x() } else { seat_x(g.to, g.n) };
        this.goos[i] = g;
        return;
    }
    let far = abs(floor - g.f);
    let best = -1;
    let least = 1000.0;
    for l in 0..2 {
        let lift = this.lifts[l];
        if !lift.own || lift.hi < max(g.f, floor) { continue; }
        let queue = 0;
        for j in 0..this.goos.len() { if this.goos[j].in_line(l, g.f, false) { queue += 1; } }
        let cost = queue * 1.4 + abs(lift.y - g.f) * 0.5 + abs(lift_x(l) - g.x) * 0.5 + if lift.stuck > 0.0 { 12.0 } else { 0.0 };
        if cost < least { least = cost; best = l; }
    }
    // One floor is a short climb, and going down is easier than going up
    if best < 0 || far == 1 || (far == 2 && floor < g.f && least > 4.0) || g.w > 45.0 {
        g.nx = "climb";
        g.up = if floor > g.f { 1 } else { -1 };
        g.climbed = 0;
        g.tx = stair_x(if g.up > 0 { g.f * 1.0 } else { g.f - 0.001 });
    } else {
        g.nx = "wait";
        g.l = best;
        let place = 0;
        for j in 0..this.goos.len() { if this.goos[j].in_line(best, g.f, true) { place += 1; } }
        let side = if g.x < lift_x(best) { -1.0 } else { 1.0 };
        g.tx = lift_x(best) + side * (0.15 + (place % 5) * 0.36);
    }
    this.goos[i] = g;
}

// `this` is a goo. Whether it's in line for a lift, on this floor or (unless `only` this floor counts) waiting on another
fn in_line(l, f, only) { this.l == l && ((this.st == "wait" && (!only || this.f == f)) || (this.st == "walk" && this.f == f)) }

// One moment for everyone on the way
fn walk(seconds) {
    let i = this.goos.len() - 1;
    while i >= 0 {
        // (Each goo moves itself, which is much quicker than looking it up for every step)
        switch this.goos[i].move_on(seconds) {
            1 => this.arrive(i),
            2 => this.plan(i),
            3 => { this.goos[i].y = this.lifts[this.goos[i].l].y; }
            _ => {}
        }
        i -= 1;
    }
}
// `this` is a goo. Answers 1 when it's where it was walking to, 2 when it needs a new plan, and 3 when it's in a lift.
fn move_on(seconds) {
    switch this.st {
        "walk" => {
            let far = this.tx - this.x;
            let step = this.v * seconds;
            // (Into the room at the end, and out to the walkway on the way)
            let z = if this.nx == "in" && this.to >= 0 && abs(far) < 0.8 { -0.2 } else { 0.6 };
            if this.z != z { this.z += limit(z - this.z, -seconds * 1.6, seconds * 1.6); }
            if abs(far) <= step { this.x = this.tx; return 1; }
            this.x += if far > 0.0 { step } else { -step };
        }
        "climb" => {
            let up = this.up;
            this.y += up * seconds * if up > 0 { 0.62 } else { 0.85 };
            let next = this.f + up;
            if (this.y - next) * up >= 0.0 {
                this.y = next * 1.0;
                this.f = next;
                this.climbed += 1;
                // (A long climb is as tiring as a long wait)
                if this.climbed > 2 { this.w += if up > 0 { 5.0 } else { 2.5 }; }
                if next == (if this.to < 0 { 0 } else { this.to / 3 }) { this.x = stair_x(if up > 0 { next - 0.001 } else { next * 1.0 }); return 2; }
            }
            this.x = stair_x(this.y);
        }
        "wait" => {
            this.w += seconds;
            if this.w > 45.0 { return 2; }
        }
        "ride" => { return 3; }
        _ => {}
    }
    0
}

fn arrive(i) {
    let g = this.goos[i];
    switch g.nx {
        "wait" => { this.goos[i].st = "wait"; return; }
        "climb" => { this.goos[i].st = "climb"; this.goos[i].y = if g.up > 0 { g.f * 1.0 } else { g.f - 0.001 }; return; }
        _ => {}
    }
    // How long the way took goes into the cheer of where they live or work, or of the place they came to see
    let felt = if g.w < 7.0 { 2.0 } else if g.w < 15.0 { 0.0 } else { 0.0 - min((g.w - 15.0) * 0.55 + 2.0, 11.0) };
    let whose = if g.h >= 0 { g.h } else { g.to };
    if whose >= 0 { this.cheer_up(whose, if felt > 0.0 && this.rooms[whose].c > 82.0 { 0.0 } else { felt }, "Waits too long for lifts"); }
    if g.to < 0 {
        if g.h >= 0 && this.rooms[g.h].q.len() > g.n { this.rooms[g.h].q[g.n] = 1; }
        this.goos.remove(i);
        return;
    }
    let to = g.to;
    if to == g.h {
        if this.rooms[to].q.len() > g.n { this.rooms[to].q[g.n] = 0; }
        // (Whoever moves in pays something at once)
        if this.rooms[to].fresh { this.rooms[to].fresh = false; this.pay(to, content(this.rooms[to].k).rent); }
        this.goos.remove(i);
        return;
    }
    let k = this.rooms[to].k;
    let party = g.wr == "party_hat";
    let open = k != "" && this.rooms[to].shut == 0 && (party || (content(k).sort == "fun" && this.rooms[to].g.len() < content(k).room));
    if !open {
        // No room for one more, so back they go
        this.goos[i].to = g.h;
        this.goos[i].w = 0.0;
        this.plan(i);
        return;
    }
    let wr = g.wr;
    this.visits += 1;
    if party { this.pay(to, 6); }
    else {
        this.pay(to, content(k).price);
        if k == "shop" { wr = ["top_hat", "bow", "crown", "straw_hat", "beanie", "wizard_hat", "chef_hat", "flowers"][random(8)]; }
        if g.h >= 0 { this.cheer_up(g.h, if k == "garden" || k == "spa" { 4.0 } else { 2.0 }, ""); }
        if wr == "sunglasses" {
            let tip = if g.w < 12.0 { 40 + this.star * 25 } else { 10 };
            this.pay(to, tip);
            this.say_so(if g.w < 12.0 { "The famous guest loved it! +" + tip } else { "The famous guest had to wait. +" + tip });
        }
    }
    this.rooms[to].g.push(#{ h: g.h, n: g.n, left: g.stay, wr: wr, id: g.id });
    this.goos.remove(i);
}

// Whoever has stayed long enough goes on, and whoever is due sets off, while there's room on the way
fn stir_up(hours) {
    let crowd = setting("crowd");
    for i in 3..this.rooms.len() {
        let j = this.rooms[i].g.len() - 1;
        while j >= 0 {
            this.rooms[i].g[j].left -= hours;
            if this.rooms[i].g[j].left <= 0.0 && this.goos.len() < crowd {
                let g = this.rooms[i].g[j];
                this.rooms[i].g.remove(j);
                let to = g.h;
                if g.h < 0 && random(4) == 0 && this.t < 20.0 { to = this.some_fun(i, false); }
                // (Staff whose day has ended go straight home)
                if g.h >= 0 && content(this.rooms[g.h].k).sort == "work" && this.t > 17.0 { to = -1; }
                this.set_off(g.h, g.n, i, to, 0.6 + random() * 0.8, g.wr);
            }
            j -= 1;
        }
    }
    // (Whoever has waited longest goes first. After an hour or so they stay where they are, and may want something else later)
    let i = 0;
    while i < this.due.len() {
        if this.due[i][0] < this.t - (if this.due[i].len() > 5 { 3.0 } else { 1.0 }) { this.due.remove(i); }
        else if this.due[i][0] <= this.t && this.goos.len() < crowd {
            let d = this.due.remove(i);
            // [when, whose, which, from, to, wears]
            let h = d[1];
            let fine = d[4] < this.rooms.len() && h < this.rooms.len();
            if fine && h >= 0 {
                let room = this.rooms[h];
                let at = if d[2] < room.q.len() { room.q[d[2]] } else { 9 };
                fine = room.shut == 0 && at == (if d[3] < 0 { 1 } else { 0 });
                if fine { this.rooms[h].q[d[2]] = 2; }
            }
            if fine { this.set_off(h, d[2], d[3], d[4], 0.7 + random() * 0.9, if d.len() > 5 { d[5] } else { "" }); }
        } else { i += 1; }
    }
}

// Somewhere open to go, or -1
fn some_fun(but, food) {
    let all = [];
    for i in 3..this.rooms.len() {
        let k = this.rooms[i].k;
        if k == "" || i == but || this.rooms[i].shut > 0 { continue; }
        if food { if k == "cafe" { all.push(i); } continue; }
        switch k { "cafe" | "garden" | "shop" | "spa" => all.push(i), "cinema" => { if this.t > 16.0 { all.push(i); all.push(i); all.push(i); } } _ => {} }
    }
    if all.len() == 0 { -1 } else { all[random(all.len())] }
}

// What everyone means to do in the hour that begins now
fn new_hour(h) {
    for i in 3..this.rooms.len() {
        let room = this.rooms[i];
        if room.k == "" || room.shut > 0 { continue; }
        let sort = content(room.k).sort;
        for n in 0..room.q.len() {
            let at = room.q[n];
            let when = this.t + random() * 0.95;
            let luck = random();
            switch sort {
                "live" => {
                    if at == 0 {
                        if (h >= 7 && h <= 8 && luck < 0.45) || (h == 9 && luck < 0.6) { this.due.push([when, i, n, i, -1]); }
                        else if (h == 12 || h == 13) && luck < 0.4 { this.go_to(when, i, n, this.some_fun(i, true)); }
                        else if h >= 10 && h <= 20 && luck < (if h > 17 { 0.34 } else { 0.12 }) { this.go_to(when, i, n, this.some_fun(i, false)); }
                    } else if at == 1 && (h > 18 || h < 6 || (h >= 16 && luck < 0.5)) { this.due.push([when, i, n, -1, i]); }
                }
                "work" => {
                    if at == 1 && ((h == 7 && luck < 0.25) || (h == 8 && luck < 0.6) || (h > 8 && h < 12)) { this.due.push([when, i, n, -1, i]); }
                    else if at == 0 && h == 12 && luck < 0.65 { this.go_to(when, i, n, this.some_fun(i, true)); }
                    else if at == 0 && ((h == 16 && luck < 0.25) || (h == 17 && luck < 0.6) || h > 17) { this.due.push([when, i, n, i, -1]); }
                }
                "stay" => {
                    if at == 1 && ((h >= 15 && luck < 0.4) || h > 17) { this.due.push([when, i, n, -1, i, "backpack"]); }
                    else if at == 0 && ((h == 9 && luck < 0.5) || h == 10) { this.due.push([when, i, n, i, -1, "backpack"]); }
                    else if at == 0 && h > 17 && h < 21 && luck < 0.4 { this.go_to(when, i, n, this.some_fun(i, false)); }
                }
                _ => {}
            }
        }
        // People from outside, more of them the better the place is liked
        if sort == "fun" && h >= 8 && h <= 20 {
            let many = (switch room.k {
                "cafe" => if h == 12 || h == 13 { 1.8 } else { 0.75 },
                "shop" => if h > 9 && h < 19 { 1.1 } else { 0.0 },
                "cinema" => if h > 16 { 2.6 } else { 0.0 },
                "spa" => if h > 9 { 0.9 } else { 0.0 },
                _ => 0.4
            }) * room.c / 70.0;
            while many > 0.0 { if random() < many { this.due.push([this.t + random() * 0.95, -1, random(1000), -1, i]); } many -= 1.0; }
        }
    }
    if h == 7 { this.dawn(); }
    if h == 18 { for i in 3..this.rooms.len() { if this.rooms[i].k == "office" && this.rooms[i].shut == 0 { this.collect(i); } } }
    if h == 10 && this.star > 1 && this.day % 2 == 0 { this.event(); }
}
fn go_to(when, i, n, to) { if to >= 0 && to != i { this.due.push([when, i, n, i, to]); } }
fn collect(i) { let about = content(this.rooms[i].k); this.pay(i, (about.rent * (0.4 + this.rooms[i].c / 110.0)).to_int()); }

// Rent, moods, and who moves out or in
fn dawn() {
    this.day += 1;
    this.last_day = this.earned;
    this.last_visits = this.visits;
    this.earned = 0;
    this.visits = 0;
    for i in 3..this.rooms.len() {
        if this.rooms[i].k == "" { continue; }
        this.rooms[i].got = 0;
        let about = content(this.rooms[i].k);
        if this.rooms[i].shut > 0 {
            this.rooms[i].shut -= 1;
            if this.rooms[i].shut == 0 {
                this.rooms[i].c = max(this.fit(i, this.rooms[i].k).n, 55.0);
                this.rooms[i].why = "";
                for n in 0..this.rooms[i].q.len() { this.rooms[i].q[n] = 1; }
                if about.sort == "live" { for n in 0..this.rooms[i].q.len() { this.due.push([this.t + random(), i, n, -1, i]); } }
            }
            continue;
        }
        if about.sort == "live" || about.sort == "stay" { this.collect(i); }
        if this.rooms[i].c < 22.0 {
            // A day off, never for good
            for n in 0..this.rooms[i].q.len() { if this.rooms[i].q[n] == 0 { this.set_off(-1, this.rooms[i].look * 3 + n, i, -1, 0.0, "backpack"); } this.rooms[i].q[n] = 1; }
            for g in 0..this.goos.len() { if this.goos[g].h == i { this.goos[g].h = -1; if this.goos[g].to == i { this.goos[g].to = -1; this.plan(g); } } }
            for j in 3..this.rooms.len() { for g in 0..this.rooms[j].g.len() { if this.rooms[j].g[g].h == i { this.rooms[j].g[g].h = -1; } } }
            this.rooms[i].shut = 1;
            this.say_so(if about.sort == "live" { "They moved out. Someone new comes tomorrow" } else { "The " + about.name.to_lower() + " is closed for a day" });
            sound("sad");
        }
    }
    // Always a way to go on: friends chip in when there's nothing to build with and little coming in
    if this.coins < 60 && this.earned < 60 { this.coins += 60; this.say_so("The neighbors chipped in 60 coins"); }
    this.avg = if this.avg == 0.0 { this.last_day * 1.0 } else { this.avg * 0.5 + this.last_day * 0.5 };
}

fn event() {
    switch random(3) {
        0 => {
            for i in shuffled(this.homes()) {
                for n in 0..5 { this.due.push([this.t + 0.1 + n * 0.15, -1, random(1000), -1, i, "party_hat"]); }
                this.say_so("A party on floor " + (i / 3) + "! Here come the guests");
                return;
            }
        }
        1 => {
            let l = random(2);
            if !this.lifts[l].own { l = 0; }
            if this.lifts[l].own { this.lifts[l].stuck = 14.0; this.say_so("Lift " + (l + 1) + " is stuck! Tap it"); sound("sad"); }
        }
        _ => {
            let best = -1;
            for i in 3..this.rooms.len() { let k = this.rooms[i].k; if k != "" && this.rooms[i].shut == 0 && content(k).sort == "fun" { best = i; } }
            if best >= 0 { this.due.push([this.t, -1, 4, -1, best, "sunglasses"]); this.say_so("A famous guest is here! Don't keep them waiting"); }
        }
    }
}
fn homes() { let all = []; for i in 3..this.rooms.len() { if this.rooms[i].k == "home" && this.rooms[i].shut == 0 { all.push(i); } } all }

/* ---- Callers (see callers.rhai) ---- */

fn caller_fits(caller) { switch caller.has { () => true, "lift" => this.lifts[0].own || this.lifts[1].own, _ => this.count_of(caller.has) > 0 } }
fn caller_words(what, n) { switch what { "cheer" => ["heart", "+" + n + " cheer"], "guests" => ["flower", counted(n, "guest")], "rush" => ["arrow", "Fast lifts"], _ => ["leaf", "Half-price floor"] } }
fn caller_gives(what, n) {
    switch what {
        "cheer" => { for i in 3..this.rooms.len() { this.cheer_up(i, n * 1.0, ""); if this.rooms[i].k != "" { let y = this.screen_y((i / 3) * tall() + 1.3); if y > 0.3 && y < 1.4 { burst(screen_x(slot_x(i % 3)), y, "rose", 6); } } } }
        "rush" => { for l in 0..2 { this.lifts[l].rush = max(this.lifts[l].rush, n * 1.0); } }
        "deal" => { this.deal = 0.5; }
        _ => {
            // To wherever there's something to pay for, or else to see somebody at home
            let to = [];
            for i in 3..this.rooms.len() { let k = this.rooms[i].k; if k != "" && this.rooms[i].shut == 0 && content(k).sort == "fun" { to.push(i); } }
            if to.len() == 0 { to = this.homes(); }
            if to.len() > 0 { for j in 0..n { this.due.push([this.t + 0.1 + j * 0.12, -1, random(1000), -1, to[j % to.len()], "party_hat"]); } }
        }
    }
}

/* ---- Lifts ---- */

fn lift_speed(lift) { [1.5, 2.2, 3.0, 4.0][lift.fast] * if lift.rush > 0.0 { 1.9 } else { 1.0 } }
fn lift_room(lift) { 4 + lift.big * 2 }
fn lift_cost(l) { [120, 480][l] }
fn reach_cost(l) { let n = 0; for f in this.lifts[l].hi + 1..this.floors + 1 { n += 12 + f * 9; } n }
fn fast_cost(l) { [180, 800, 3000][min(this.lifts[l].fast, 2)] }
fn big_cost(l) { [160, 750][min(this.lifts[l].big, 1)] }

// Whether someone wants to be let out or in further on, each way: [below, here, above]
fn calls(l, floor) {
    let below = 0;
    let here = 0;
    let above = 0;
    for i in 0..this.goos.len() {
        let f = this.goos[i].asks(l);
        if f < 0 { continue; }
        if f < floor { below += 1; } else if f > floor { above += 1; } else { here += 1; }
    }
    [below, here, above]
}

// `this` is a goo. The floor it needs a lift to come to, or -1.
fn asks(l) { if this.l != l || this.st == "walk" { -1 } else if this.st == "ride" { if this.to < 0 { 0 } else { this.to / 3 } } else { this.f } }

// Lets goos out and in at a floor, and answers how many moved
fn doors(l, floor) {
    let room = this.lift_room(this.lifts[l]);
    let moved = 0;
    let i = this.goos.len() - 1;
    while i >= 0 {
        if this.goos[i].l == l && this.goos[i].st == "ride" {
            let to = this.goos[i].to;
            if (if to < 0 { 0 } else { to / 3 }) == floor {
                this.goos[i].f = floor;
                this.goos[i].y = floor * 1.0;
                this.goos[i].z = 0.3;
                this.plan(i);
                moved += 1;
            } else { room -= 1; }
        }
        i -= 1;
    }
    // Longest wait first, as they came
    for i in 0..this.goos.len() {
        if room == 0 { break; }
        if this.goos[i].l == l && this.goos[i].st == "wait" && this.goos[i].f == floor {
            this.goos[i].st = "ride";
            this.goos[i].x = lift_x(l) + [-0.2, 0.2, 0.0, 0.22, -0.22, 0.08, -0.1, 0.16][room % 8];
            this.goos[i].z = [-0.15, -0.2, -0.45, -0.5, -0.55, -0.6, -0.3, -0.35][room % 8];
            room -= 1;
            moved += 1;
        }
    }
    moved
}

fn run_lift(l, seconds) {
    if this.lifts[l].rush > 0.0 { this.lifts[l].rush -= seconds; }
    if this.lifts[l].rest > 0.0 { this.lifts[l].rest -= seconds; }
    if this.lifts[l].stuck > 0.0 { this.lifts[l].stuck -= seconds; return; }
    if this.lifts[l].wait > 0.0 { this.lifts[l].wait -= seconds * if this.lifts[l].rush > 0.0 { 2.0 } else { 1.0 }; return; }
    let dir = this.lifts[l].dir;
    let was = this.lifts[l].y;
    let floor = was.round().to_int();
    if dir != 0 {
        let y = was + dir * this.lift_speed(this.lifts[l]) * seconds;
        // (Stops are only looked for as it comes to a floor)
        let next = if dir > 0 { (was + 0.0001).floor().to_int() + 1 } else { (was - 0.0001).ceiling().to_int() - 1 };
        if (y - next) * dir < 0.0 { this.lifts[l].y = y; return; }
        this.lifts[l].y = y;
        floor = next;
    }
    let want = this.calls(l, floor);
    if want[1] > 0 {
        let moved = this.doors(l, floor);
        if moved > 0 {
            this.lifts[l].y = floor * 1.0;
            this.lifts[l].wait = 0.55 + moved * 0.09;
            want = this.calls(l, floor);
        }
    }
    // On the same way while anyone wants to, and then the other
    let up = want[2] > 0;
    let down = want[0] > 0;
    let head = if dir > 0 && up { 1 } else if dir < 0 && down { -1 } else if up && (!down || want[2] >= want[0]) { 1 } else if down { -1 } else { 0 };
    if head != dir || head == 0 { this.lifts[l].y = floor * 1.0; }
    this.lifts[l].dir = head;
    // (Nobody wants it, so it looks again in a moment)
    if head == 0 { this.lifts[l].wait = max(this.lifts[l].wait, 0.12); }
}

fn hurry(l) {
    let lift = this.lifts[l];
    if lift.stuck > 0.0 { this.lifts[l].stuck = 0.0; this.coins += 5; this.say_so("Fixed! +5"); sound("goal"); return true; }
    if lift.rest > 0.0 { return false; }
    this.lifts[l].rush = 5.0;
    this.lifts[l].rest = 14.0;
    burst(screen_x(lift_x(l)), this.screen_y(lift.y * tall() + 0.8), "gold", 14);
    sound("whoosh");
    true
}

/* ---- Goals and stars ---- */

fn goal_now() { let all = content("goals"); if this.goal < all.len() { all[this.goal] } else { this.far_goal() } }
// After the observatory they go on without end
fn far_goal() {
    let n = this.goal - content("goals").len();
    if n % 2 == 0 { #{ star: 5, what: "people", n: 100 + n * 6, says: "Have " + counted((100 + n * 6), "goo") + " in the tower", pay: 1500 + n * 250 } }
    else { let want = 5000 + n * 800; #{ star: 5, what: "earn", n: want, says: "Earn " + counted(want, "coin") + " in a day", pay: 2000 + n * 250 } }
}
fn count_of(k) { let n = 0; for r in this.rooms { if r.k == k { n += 1; } } n }
fn goal_at(goal) {
    switch goal.what {
        "have" => this.count_of(goal.k),
        "floors" => this.floors,
        "lifts" => { let n = 0; for l in this.lifts { if l.own { n += 1; } } n }
        "reach" => max(this.lifts[0].hi, this.lifts[1].hi),
        "people" => this.people(),
        "visits" => max(this.visits, this.last_visits),
        "earn" => max(this.earned, this.last_day),
        "cheer" => this.cheer(),
        "king" => { for r in this.rooms { if r.k == "pent" { return if r.shut > 0 || r.q[0] == 1 { 0 } else { r.c.to_int() }; } } 0 }
        "dome" => if this.dome { 1 } else { 0 },
        _ => 0
    }
}
fn check_goal() {
    let goal = this.goal_now();
    if this.goal_at(goal) < goal.n { return; }
    this.goal += 1;
    this.coins += goal.pay;
    rise("+" + goal.pay, 0.5, 0.3, 0.07, "gold");
    burst(0.5, 0.19, "gold", 20);
    let next = this.goal_now();
    if next.star > this.star {
        this.star += 1;
        sound("star");
        for i in 0..5 { burst(0.15 + i * 0.17, 0.45, ["g0", "gold", "g1", "g2", "g4"][i], 16); }
        this.sheet = "";
        this.tell("star" + this.star);
    } else { sound("goal"); }
}

/* ---- Building ---- */

fn can_grow() { this.floors < this.most_floors() }
fn add_floor() {
    if !this.can_grow() {
        if this.star == 4 && !this.dome && this.floors >= 20 { this.add_dome(); return; }
        sound("no");
        this.say_so(if this.star < 5 { "Your next star lets you build higher" } else { "You've reached the stars!" });
        return;
    }
    if !this.spend(this.floor_cost()) { return; }
    this.deal = 1.0;
    this.floors += 1;
    for s in 0..3 { this.rooms.push(a_room("", s)); }
    sound("floor");
    shake(0.25);
    this.sheet = "";
    this.show_floor(this.floors);
    let y = this.screen_y(this.floors * tall() + 1.0);
    for x in 0..5 { burst(0.1 + x * 0.2, y, "slab", 8); }
}
fn add_dome() {
    if !this.spend(this.dome_cost()) { return; }
    this.dome = true;
    this.sheet = "";
    this.show_floor(this.floors + 1);
    sound("floor");
    shake(0.4);
}
// Brings a floor into the part of the view that nothing covers
fn show_floor(f) { this.aim = this.near_look(f * tall() + 1.1 - (0.8 - (0.21 + this.bottom()) / 2.0) * wide()); }
fn near_look(y) { let least = (this.bottom() - 0.8) * wide() - 1.25; limit(y, least, max(this.top_of() - 1.0, least)) }
// Where the buttons or an open sheet begin
fn bottom() { if this.sheet == "" { bar_y() } else { this.sheet_top() } }

fn build(k) {
    let about = content(k);
    let i = this.pick;
    if i < 3 || i >= this.rooms.len() || this.rooms[i].k != "" { return; }
    if about.star > this.star { sound("no"); this.say_so("The " + about.name.to_lower() + " comes with star " + about.star); return; }
    if about.one == true && this.count_of(k) > 0 { sound("no"); this.say_so("There's only one King"); return; }
    if about.high != () && i / 3 < about.high { sound("no"); this.say_so("The King wants floor " + about.high + " or higher"); return; }
    if !this.spend(this.cost_of(k)) { return; }
    this.put_room(i, k);
    this.sheet = "";
    sound("build");
    let y = this.screen_y(i / 3 * tall() + 1.0);
    for n in 0..3 { burst(screen_x(slot_x(i % 3)) + (n - 1) * 0.07, y, ["gold", "g1", "g0"][n], 9); }
}

/* ---- What can be pressed ---- */

// The tower itself is pressed and dragged anywhere (on_press), so only buttons are spots.
fn bar_y() { 1.452 }
fn bar() {
    let all = [];
    all.push(#{ id: "floor", x: 0.03, y: bar_y(), w: 0.4, h: 0.125, label: if this.can_grow() { "New floor, " + counted(this.floor_cost(), "coin") } else { "New floor, with your next star" } });
    all.push(#{ id: "lifts", x: 0.45, y: bar_y(), w: 0.3, h: 0.125, label: "Lifts" });
    all.push(#{ id: "fast", x: 0.77, y: bar_y(), w: 0.2, h: 0.125, label: if this.fast { "Normal speed" } else { "Go faster" } });
    all
}
fn cards() { let all = []; for k in content("kinds") { if content(k).star <= this.star + 1 { all.push(k); } } all }
fn sheet_top() {
    switch this.sheet { "build" => 1.575 - 0.115 - ((this.cards().len() + 3) / 4) * 0.2, "lifts" => 0.985, "room" => 1.13, _ => 1.6 }
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.away != () { return card_spots([["take", "Collect"]]); }
    if this.asking() { return this.caller_spots(); }
    if this.sheet == "" { let all = this.bar(); let caller = this.caller_button(0.884, 0.25); if caller != () { all.push(caller); } return all; }
    let top = this.sheet_top();
    let all = [];
    if this.sheet == "build" {
        let list = this.cards();
        for i in 0..list.len() {
            let about = content(list[i]);
            all.push(#{ id: "make " + list[i], x: 0.035 + (i % 4) * 0.2345, y: top + 0.105 + (i / 4) * 0.2, w: 0.226, h: 0.19, label: about.name + ", " + if about.star > this.star { "with star " + about.star } else { counted(this.cost_of(list[i]), "coin") + ". " + about.about } });
        }
    } else if this.sheet == "lifts" {
        for l in 0..2 {
            let y = top + 0.11 + l * 0.235;
            if !this.lifts[l].own { all.push(#{ id: "buy " + l, x: 0.24, y: y + 0.02, w: 0.7, h: 0.17, label: "Add lift " + (l + 1) + ", " + counted(lift_cost(l), "coin") }); continue; }
            let what = ["reach", "faster", "bigger"];
            for n in 0..3 { all.push(#{ id: what[n] + " " + l, x: 0.2 + n * 0.256, y: y, w: 0.246, h: 0.21, label: "Lift " + (l + 1) + ", " + ["go up to floor " + this.floors, "faster", "more room"][n] }); }
        }
    } else {
        all.push(#{ id: "clear", x: 0.05, y: 1.45, w: 0.5, h: 0.11, label: "Take this room out, for " + counted((this.cost_of(this.rooms[this.pick].k) * 0.6).to_int(), "coin") + " back" });
    }
    all.push(#{ id: "close", x: 0.85, y: top + 0.012, w: 0.12, h: 0.09, label: "Close" });
    all
}

fn on_spot(id) {
    this.keys = false;
    if this.talk_spot(id) { return "keep"; }
    if this.caller_spot(id) { return "keep"; }
    let at = id.split(" ");
    switch at[0] {
        "take" => { this.take_away(); }
        "floor" => this.add_floor(),
        "lifts" => { this.sheet = "lifts"; sound("tap"); }
        "fast" => { this.fast = !this.fast; sound("tap"); }
        "close" => { this.sheet = ""; this.aim = this.near_look(this.look); sound("tap"); }
        "make" => this.build(at[1]),
        "clear" => { if this.sheet != "room" { return false; } this.clear_room(this.pick); this.sheet = "build"; sound("tap"); }
        "buy" => { let l = parse_int(at[1]); if this.spend(lift_cost(l)) { this.lifts[l].own = true; this.lifts[l].hi = this.floors; sound("build"); this.sheet = ""; this.show_floor(1); } }
        "reach" => { let l = parse_int(at[1]); if this.lifts[l].hi >= this.floors { sound("no"); this.say_so("It goes to every floor there is"); } else if this.spend(this.reach_cost(l)) { this.lifts[l].hi = this.floors; sound("build"); } }
        "faster" => { let l = parse_int(at[1]); if this.lifts[l].fast > 2 { sound("no"); } else if this.spend(this.fast_cost(l)) { this.lifts[l].fast += 1; sound("build"); } }
        "bigger" => { let l = parse_int(at[1]); if this.lifts[l].big > 1 { sound("no"); } else if this.spend(this.big_cost(l)) { this.lifts[l].big += 1; sound("build"); } }
        _ => return false
    }
    "keep"
}
// A room, a lift, or the roof, at a place in the tower: its column (0, 2, and 4 are rooms, 1 and 3 lifts) and its floor
fn choose(c, f) {
    if f > this.floors { if this.sheet == "" && f == this.floors + 1 { this.add_floor(); } else { this.sheet = ""; } return; }
    if c == 1 || c == 3 {
        let l = c / 2;
        if this.lifts[l].own && this.sheet == "" { if this.hurry(l) { return; } this.say_so("Lift " + (l + 1) + " needs a moment"); return; }
        this.sheet = "lifts";
        sound("tap");
        return;
    }
    if f < 1 || c > 4 { this.sheet = ""; this.aim = this.near_look(this.look); return; }
    this.pick = f * 3 + c / 2;
    this.sheet = if this.rooms[this.pick].k == "" { "build" } else { "room" };
    this.show_floor(f);
    sound("tap");
}

fn on_press(x, y) {
    if this.away != () || this.asking() || y < 0.21 || y > this.sheet_top() { this.from = (); return false; }
    this.from = [x, y, this.look, false, y];
    this.speed = 0.0;
    "keep"
}
fn on_move(x, y) {
    if this.from == () { return false; }
    let far = y - this.from[1];
    if !this.from[3] && abs(far) < 0.022 { return false; }
    this.from[3] = true;
    this.aim = ();
    this.look = this.near_look(this.from[2] + far * wide());
    this.speed = this.speed * 0.5 + (y - this.from[4]) * wide() * 15.0;
    this.from[4] = y;
    "keep"
}
fn on_release(x, y) {
    if this.from == () { return false; }
    let moved = this.from[3];
    this.from = ();
    if moved { return "keep"; }
    this.keys = false;
    let up = this.look + ((0.8 - y) * wide() + 0.05) / 0.982;
    let sx = (x - 0.5) * wide();
    let c = -1;
    for l in 0..2 { if abs(sx - lift_x(l)) <= 0.62 { c = 1 + l * 2; } }
    for s in 0..3 { if abs(sx - slot_x(s)) < 1.35 { c = s * 2; } }
    if c < 0 { c = 5; }
    this.choose(c, (up / tall()).floor().to_int());
    "keep"
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.away != () { if key == "Enter" || key == " " { this.take_away(); return true; } return false; }
    if this.sheet == "" && this.caller_key(key) { return true; }
    if this.asking() { return false; }
    if key == "Backspace" || key == "Escape" { if this.sheet == "" { return false; } this.sheet = ""; this.aim = this.near_look(this.look); sound("tap"); return true; }
    if this.sheet != "" { return false; }
    switch key {
        "n" => { this.add_floor(); return true; }
        "l" => { this.sheet = "lifts"; sound("tap"); return true; }
        "f" => { this.fast = !this.fast; sound("tap"); return true; }
        "Enter" | " " => { this.keys = true; this.choose(this.cur[0], this.cur[1]); return true; }
        "ArrowUp" => this.cur[1] = min(this.cur[1] + 1, this.floors + 1),
        "ArrowDown" => this.cur[1] = max(this.cur[1] - 1, 1),
        "ArrowLeft" => this.cur[0] = max(this.cur[0] - 1, 0),
        "ArrowRight" => this.cur[0] = min(this.cur[0] + 1, 4),
        _ => return false
    }
    this.keys = true;
    this.show_floor(this.cur[1]);
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.from != () && fingers().len() == 0 { this.from = (); }
    this.time += seconds;
    this.note_frame(seconds);
    // The view goes on a little after a drag, or to where it's sent
    if this.aim != () {
        this.look += (this.aim - this.look) * min(seconds * 7.0, 1.0);
        if abs(this.aim - this.look) < 0.01 { this.aim = (); }
    } else if this.from == () && this.speed != 0.0 {
        this.look = this.near_look(this.look + this.speed * seconds);
        this.speed *= max(1.0 - seconds * 4.0, 0.0);
        if abs(this.speed) < 0.05 { this.speed = 0.0; }
    }
    this.welcome_back();
    if this.talk_frame(seconds) || this.away != () || (this.sheet == "" && this.callers_frame(seconds)) { return true; }
    for n in 0..if this.fast { 3 } else { 1 } { this.go_on_by(seconds); }
    true
}

fn go_on_by(seconds) {
    // Nights go by quickly once everyone's in bed
    let asleep = (this.t > 22.5 || this.t < 5.6) && this.goos.len() < 3;
    let hours = seconds * 24.0 / setting("day_seconds") * if asleep { 5.0 } else { 1.0 };
    this.t += hours;
    if this.t >= 24.0 { this.t -= 24.0; for i in 0..this.due.len() { this.due[i][0] -= 24.0; } }
    for l in 0..2 { if this.lifts[l].own { this.run_lift(l, seconds); } }
    this.walk(seconds);
    this.tick += hours;
    if this.tick < 0.03 { return; }
    let h = this.t.to_int();
    if h != this.hour { this.hour = h; this.new_hour(h); this.drift(); }
    this.stir_up(this.tick);
    this.tick = 0.0;
    this.check_goal();
}

// Each room's cheer goes slowly toward how good its place is
fn drift() {
    for i in 3..this.rooms.len() {
        if this.rooms[i].k == "" || this.rooms[i].shut > 0 { continue; }
        let fits = this.fit(i, this.rooms[i].k);
        this.rooms[i].c += (fits.n - this.rooms[i].c) * 0.045;
        if fits.why != "" { this.rooms[i].why = fits.why; } else if this.rooms[i].c > 60.0 { this.rooms[i].why = ""; }
    }
}

fn finished() { false }
fn status() { "Day " + this.day + ", " + this.star + (if this.star == 1 { " star, " } else { " stars, " }) + counted(this.people(), "goo") }

/* ---- Drawing ---- */

fn lit_bx(x, y, z, w, h, d, color) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color, look: "glow" }); }
fn plant(x, z, h) { put_can(x, h * 0.17, z, h * 0.42, h * 0.34, "pot", 1.25); put_bush(x, h * 0.66, z, h * 0.7, h * 0.76, "bush"); }
fn hanging(x, y, z, color) { put_can(x, (y + 2.04) / 2.0, z, 0.03, 2.04 - y, "steel"); put_can(x, y, z, 0.34, 0.2, color, 0.35); solid_ball(#{ x: x, y: y - 0.11, z: z, size: 0.15, color: "lampglow", look: "glow" }); }
// (Walls are bright by themselves, since the floor above keeps the sun out)
fn shell(wall, floor) { lit_bx(0, 1.02, -1.12, 2.8, 2.04, 0.08, mix(wall, "#2a1c50", 0.3)); put_box(0, 0.02, -0.38, 2.8, 0.04, 1.46, floor); put_box(0, 0.1, -1.06, 2.8, 0.12, 0.05, "frame"); }
fn window(x, y, w, h) { put_box(x, y, -1.06, w + 0.14, h + 0.14, 0.06, "frame", 0.03); lit_bx(x, y, -1.03, w, h, 0.05, mix("glass_day", "#1a4a90", 0.3)); put_box(x, y, -1.0, 0.05, h, 0.04, "frame"); put_box(x, y, -1.0, w, 0.05, 0.04, "frame"); }
fn art_on(x, y, w, h, a, b) { put_box(x, y, -1.05, w, h, 0.06, "frame", 0.02); put_box(x, y, -1.02, w - 0.1, h - 0.1, 0.05, a); put_ball(x + 0.02, y - 0.02, -1.0, min(w, h) * 0.42, b); }

// What a kind of room looks like, once for each look it can have
fn room_model(k, look) {
    let name = k + look;
    if !model(name) { return name; }
    switch k {
        "home" => {
            shell("wall" + look, ["floor1", "floor2", "floor3", "floor1"][look]);
            if look % 2 == 0 {
                // A sofa, a lamp, and a rug
                let c = ["sofa", "", "sofa2"][look];
                put_box(-0.55, 0.22, -0.72, 1.15, 0.28, 0.5, c, 0.08); put_box(-0.55, 0.5, -0.92, 1.15, 0.5, 0.16, c, 0.07);
                for s in [-1, 1] { put_box(-0.55 + s * 0.57, 0.34, -0.72, 0.15, 0.42, 0.54, c, 0.06); }
                put_can(-0.1, 0.05, 0.0, 1.5, 0.025, "cake");
                window(0.72, 1.25, 0.6, 0.66);
                put_can(1.12, 0.62, -0.8, 0.05, 1.2, "steel"); put_can(1.12, 1.24, -0.8, 0.36, 0.3, "lampglow", 0.6);
                art_on(-0.6, 1.36, 0.62, 0.5, "g5", "gold");
                plant(0.62, -0.82, 0.55);
            } else {
                // A bed, a table, and a shelf of books
                put_box(-0.66, 0.18, -0.6, 1.2, 0.2, 0.74, "trim2", 0.04); put_box(-0.66, 0.32, -0.6, 1.14, 0.16, 0.7, "bed", 0.06); put_box(-0.44, 0.38, -0.6, 0.72, 0.14, 0.73, if look == 1 { "quilt" } else { "rose" }, 0.05);
                put_box(-1.24, 0.42, -0.6, 0.1, 0.72, 0.78, "trim2", 0.04); put_box(-1.06, 0.46, -0.6, 0.26, 0.12, 0.5, "light", 0.05);
                window(-0.62, 1.32, 0.66, 0.56);
                put_box(0.7, 1.3, -0.98, 0.86, 0.06, 0.22, "frame");
                for b in 0..5 { put_box(0.42 + b * 0.12, 1.33 + 0.13 + (b % 2) * 0.02, -0.98, 0.09, 0.26 + (b % 2) * 0.04, 0.17, "g" + (b * 3 + look) % 8); }
                put_can(0.72, 0.24, -0.55, 0.08, 0.46, "steel"); put_can(0.72, 0.48, -0.55, 0.66, 0.05, "table"); put_can(0.66, 0.56, -0.55, 0.12, 0.12, "g7", 1.2);
                hanging(0.72, 1.62, -0.45, "g3");
                plant(1.16, -0.82, 0.62);
            }
        }
        "cafe" => {
            shell("wallcafe", "tile");
            for i in 0..5 { put_box(-1.12 + i * 0.56, 1.86, -0.92, 0.29, 0.1, 0.44, if i % 2 == 0 { "light" } else { "g7" }, 0.03); put_box(-0.84 + i * 0.56, 1.86, -0.92, 0.27, 0.1, 0.44, if i % 2 == 0 { "g7" } else { "light" }, 0.03); }
            put_box(-0.62, 0.36, -0.72, 1.3, 0.68, 0.42, "wallspa", 0.04); put_box(-0.62, 0.73, -0.7, 1.42, 0.08, 0.52, "light", 0.03);
            put_box(-1.05, 0.95, -0.78, 0.34, 0.38, 0.3, "steel", 0.05); put_can(-1.05, 0.86, -0.58, 0.1, 0.12, "light");
            put_can(-0.5, 0.8, -0.65, 0.34, 0.04, "light"); put_can(-0.5, 0.89, -0.65, 0.28, 0.16, "cake"); put_ball(-0.5, 1.0, -0.65, 0.09, "berry");
            for i in 0..3 { put_ball(-0.16 + i * 0.1, 0.83, -0.62, 0.12, ["g3", "pot", "g3"][i]); }
            put_box(-0.5, 1.36, -1.05, 0.98, 0.52, 0.05, "black", 0.03); for i in 0..3 { put_box(-0.62 + i * 0.05, 1.48 - i * 0.13, -1.01, 0.5 - i * 0.1, 0.035, 0.03, ["gold", "light", "light"][i]); }
            put_can(0.7, 0.22, -0.4, 0.07, 0.42, "steel"); put_can(0.7, 0.45, -0.4, 0.6, 0.05, "light"); put_can(0.62, 0.52, -0.4, 0.11, 0.1, "g0", 1.2);
            hanging(0.7, 1.55, -0.4, "gold");
            art_on(0.78, 1.3, 0.5, 0.5, "light", "pot");
        }
        "office" => {
            shell("walloffice", "floor2");
            for i in 0..2 {
                let x = -0.72 + i * 1.34;
                put_box(x, 0.5, -0.7, 0.95, 0.07, 0.46, "light", 0.02); for s in [-1, 1] { put_box(x + s * 0.42, 0.24, -0.7, 0.05, 0.46, 0.4, "steel"); }
                put_box(x - 0.06, 0.82, -0.8, 0.5, 0.36, 0.05, "black", 0.03); lit_bx(x - 0.06, 0.82, -0.77, 0.42, 0.28, 0.04, "screen"); put_can(x - 0.06, 0.58, -0.8, 0.07, 0.14, "steel");
                put_box(x + 0.33, 0.6, -0.66, 0.18, 0.14, 0.2, ["g3", "g5"][i], 0.02);
            }
            window(-0.72, 1.48, 0.9, 0.5); 
            put_box(0.62, 1.45, -1.04, 0.9, 0.56, 0.05, "light", 0.02); for i in 0..4 { put_box(0.32 + i * 0.2, 1.3 + i * 0.06, -1.0, 0.11, 0.18 + i * 0.12, 0.04, ["g1", "g3", "g5", "g2"][i]); }
            plant(1.2, -0.5, 0.6);
        }
        "garden" => {
            shell("wallgarden", "grass");
            solid_block(#{ x: 0, y: 0.08, z: -0.45, w: 2.74, h: 0.12, d: 1.3, color: "grass", look: "grass" });
            solid_tree(#{ x: -0.86, y: 0.1, z: -0.7, w: 0.95, h: 1.72, color: "leaves", trunk: "trunk", seed: 3 });
            for i in 0..3 { put_bush(-0.1 + i * 0.52, 0.32, -0.9 + (i % 2) * 0.1, 0.55, 0.5, if i == 1 { "leaves" } else { "bush" }); }
            for i in 0..7 { let x = -1.15 + i * 0.38; let z = -0.05 - (i % 3) * 0.13; put_can(x, 0.24, z, 0.03, 0.24, "leaves"); put_ball(x, 0.4, z, 0.17, ["rose", "gold", "g4", "light", "g7", "g3", "rose"][i]); put_ball(x, 0.41, z + 0.06, 0.07, "gold"); }
            put_can(0.62, 0.2, -0.42, 0.6, 0.2, "frame", 0.8); put_can(0.62, 0.3, -0.42, 0.44, 0.04, "water"); put_can(0.62, 0.42, -0.42, 0.09, 0.3, "frame"); put_ball(0.62, 0.62, -0.42, 0.15, "water");
            put_ball(-1.0, 1.72, -1.02, 0.34, "sun");
        }
        "shop" => {
            shell("wallshop", "floor4");
            for r in 0..2 { put_box(-0.62, 0.92 + r * 0.55, -0.95, 1.36, 0.05, 0.3, "frame"); for i in 0..3 { let x = -1.06 + i * 0.44; let y = 0.95 + r * 0.55; let c = "g" + (i * 2 + r * 3) % 8; put_can(x, y + 0.02, -0.92, 0.36, 0.035, c); if (i + r) % 2 == 0 { put_can(x, y + 0.13, -0.92, 0.2, 0.2, c, 1.1); put_can(x, y + 0.07, -0.92, 0.215, 0.05, "light"); } else { put_can(x, y + 0.18, -0.92, 0.24, 0.32, c, 0.05); } } }
            put_box(-0.62, 0.3, -0.62, 1.3, 0.56, 0.4, "wall1", 0.05); put_box(-0.62, 0.6, -0.62, 1.4, 0.06, 0.48, "light", 0.02); put_box(-0.3, 0.72, -0.62, 0.26, 0.2, 0.22, "g7", 0.04);
            put_box(0.78, 1.02, -1.02, 0.76, 1.5, 0.06, "gold", 0.05); put_box(0.78, 1.02, -0.98, 0.64, 1.38, 0.05, "glassy", 0.04);
            put_can(1.18, 0.4, -0.5, 0.05, 0.8, "steel"); put_ball(1.18, 0.86, -0.5, 0.22, "cake"); put_can(1.18, 0.96, -0.5, 0.42, 0.03, "berry"); put_can(1.18, 1.05, -0.5, 0.23, 0.18, "berry");
            put_can(0.62, 0.05, -0.2, 0.9, 0.025, "berry");
        }
        "ice" => {
            shell("wallice", "ice");
            for i in 0..8 { let h = [0.42, 0.24, 0.36, 0.2, 0.5, 0.28, 0.38, 0.22][i]; solid_can(#{ x: -1.22 + i * 0.35, y: 2.04 - h / 2.0, z: -0.9 + (i % 2) * 0.3, w: 0.15, h: h, top: 1.0, roll: 180, color: "ice", look: "jelly" }); }
            solid_ball(#{ x: -0.62, y: 0.52, z: -0.68, w: 1.35, h: 1.2, d: 0.9, color: "snow" });
            put_can(-0.62, 0.3, -0.24, 0.56, 0.56, "ice2"); solid_ball(#{ x: -0.62, y: 0.3, z: -0.18, w: 0.44, h: 0.62, d: 0.3, color: "black" });
            for i in 0..3 { solid_block(#{ x: 0.72 + [0.0, 0.4, 0.18][i], y: 0.2 + [0.0, 0.0, 0.34][i], z: -0.78, w: 0.36, h: 0.34, d: 0.36, round: 0.04, turn: [8, -10, 20][i], color: "ice2", look: "jelly" }); }
            for i in 0..4 { put_ball(-0.1 + i * 0.36, 0.05, -0.05 - (i % 2) * 0.12, 0.2, "snow"); }
            window(0.72, 1.36, 0.66, 0.5);
        }
        "cinema" => {
            shell("wallcinema", "carpet");
            put_box(0, 1.32, -1.05, 1.86, 1.02, 0.05, "black", 0.03); lit_bx(0, 1.32, -1.01, 1.7, 0.88, 0.04, "film");
            for s in [-1, 1] { for i in 0..3 { put_can(s * (1.02 + i * 0.13), 1.05, -0.9 + (i % 2) * 0.06, 0.17, 1.94, "curtain"); } }
            put_box(0, 1.92, -0.82, 2.76, 0.2, 0.1, "curtain", 0.05); for i in 0..9 { put_ball(-1.2 + i * 0.3, 1.81, -0.76, 0.1, "gold"); }
            for i in 0..4 { let x = -0.93 + i * 0.62; put_box(x, 0.22, -0.32, 0.5, 0.18, 0.4, "seat", 0.07); put_box(x, 0.4, -0.1, 0.5, 0.42, 0.12, "seat", 0.08); }
        }
        "guest" => {
            shell("wallguest", "floor4");
            put_box(-0.6, 0.18, -0.6, 1.36, 0.2, 0.8, "gold", 0.04); put_box(-0.6, 0.34, -0.6, 1.3, 0.18, 0.76, "bed", 0.07); put_box(-0.36, 0.42, -0.6, 0.84, 0.14, 0.79, "g4", 0.06); put_box(-1.26, 0.6, -0.6, 0.1, 1.06, 0.84, "gold", 0.05); put_box(-1.04, 0.5, -0.6, 0.28, 0.13, 0.56, "light", 0.06);
            window(-0.5, 1.4, 0.8, 0.56); for s in [-1, 1] { put_box(-0.5 + s * 0.56, 1.36, -0.98, 0.22, 0.9, 0.08, "g1", 0.05); }
            put_box(0.62, 0.26, -0.8, 0.5, 0.46, 0.36, "trim2", 0.03); put_can(0.62, 0.62, -0.8, 0.06, 0.26, "gold"); put_can(0.62, 0.82, -0.8, 0.32, 0.24, "lampglow", 0.6);
            put_box(1.12, 0.25, -0.5, 0.42, 0.42, 0.2, "g3", 0.06); put_box(1.12, 0.49, -0.5, 0.16, 0.06, 0.05, "black", 0.02);
            art_on(0.72, 1.44, 0.5, 0.42, "g0", "sun");
        }
        "spa" => {
            shell("wallspa", "tile");
            put_box(-0.1, 0.2, -0.5, 2.2, 0.38, 0.95, "light", 0.08); put_box(-0.1, 0.36, -0.5, 1.96, 0.1, 0.74, "mud", 0.04);
            for i in 0..5 { put_ball(-0.8 + i * 0.36, 0.42, -0.4 - (i % 2) * 0.2, 0.12 + (i % 3) * 0.03, "mud"); }
            for i in 0..3 { put_box(1.14, 0.12 + i * 0.12, -0.4, 0.38, 0.1, 0.3, ["g1", "light", "g0"][i], 0.04); }
            for s in [-1, 1] { put_can(s * 1.18, 0.7, -0.95, 0.24, 0.5, "pot", 1.2); put_bush(s * 1.18, 1.2, -0.95, 0.42, 0.75, "leaves"); }
            window(0, 1.45, 1.1, 0.5);
            hanging(-0.75, 1.66, -0.5, "g3"); hanging(0.75, 1.66, -0.5, "g3");
        }
        "pent" => {
            shell("wallpent", "royal");
            put_can(0, 0.06, -0.3, 1.9, 0.05, "velvet");
            put_box(-0.55, 0.3, -0.72, 0.86, 0.5, 0.6, "gold", 0.06); put_box(-0.55, 0.56, -0.66, 0.7, 0.14, 0.5, "velvet", 0.06); put_box(-0.55, 1.0, -0.98, 0.86, 1.3, 0.14, "gold", 0.08); put_box(-0.55, 0.98, -0.9, 0.66, 1.02, 0.08, "velvet", 0.06);
            for i in 0..3 { put_ball(-0.87 + i * 0.32, 1.7 + (i % 2) * 0.08, -0.98, 0.15, ["g7", "g0", "g7"][i]); }
            for s in [-1, 1] { for i in 0..2 { put_can(s * (1.12 + i * 0.13), 1.1, -0.95, 0.17, 1.84, "velvet"); } }
            window(0.5, 1.2, 0.72, 0.9);
            put_can(1.0, 0.5, -0.5, 0.06, 0.96, "gold"); put_can(1.0, 0.06, -0.5, 0.34, 0.08, "gold"); for i in 0..3 { put_can(0.84 + i * 0.16, 1.08, -0.5, 0.06, 0.2, "light"); solid_ball(#{ x: 0.84 + i * 0.16, y: 1.23, z: -0.5, w: 0.08, h: 0.13, d: 0.08, color: "gold", look: "glow" }); }
        }
        "lobby" => {
            shell("walllobby", "tile");
            if look == 0 {
                window(0.3, 1.2, 0.9, 0.9); plant(1.1, -0.8, 0.8);
                put_box(-0.95, 0.95, -1.03, 0.1, 1.8, 0.1, "gold"); 
                put_can(-0.7, 0.04, 0.0, 1.1, 0.02, "g7");
            } else if look == 1 {
                put_box(-0.0, 0.42, -0.62, 1.7, 0.8, 0.46, "trim", 0.08); put_box(0, 0.84, -0.6, 1.84, 0.08, 0.6, "gold", 0.03); solid_star(#{ x: 0, y: 0.44, z: -0.38, w: 0.42, h: 0.42, d: 0.08, color: "gold" });
                put_box(0, 1.46, -1.04, 1.5, 0.5, 0.05, "trim2", 0.04); for i in 0..3 { put_ball(-0.4 + i * 0.4, 1.46, -1.0, 0.26, ["g0", "g1", "g2"][i]); }
                hanging(-0.95, 1.6, -0.4, "gold"); hanging(0.95, 1.6, -0.4, "gold");
            } else {
                put_box(-0.5, 0.22, -0.74, 1.2, 0.28, 0.5, "g5", 0.08); put_box(-0.5, 0.5, -0.94, 1.2, 0.5, 0.16, "g5", 0.07); window(0.55, 1.35, 1.0, 0.6); plant(0.6, -0.8, 0.7); art_on(-0.6, 1.4, 0.6, 0.5, "g3", "g7"); put_can(1.1, 0.3, -0.6, 0.3, 0.6, "steel");
            }
        }
        _ => {
            // Empty, with a paint pot, a ladder, and a bare wall
            put_box(0, 1.02, -1.12, 2.8, 2.04, 0.08, "wallempty"); put_box(0, 0.02, -0.38, 2.8, 0.04, 1.46, "stairback");
            for s in [-1, 1] { solid_block(#{ x: 0.95 + s * 0.13, y: 0.62, z: -0.95, w: 0.05, h: 1.26, d: 0.06, tilt: -8, color: "gold" }); }
            for i in 0..4 { put_box(0.95, 0.25 + i * 0.27, -0.92 - i * 0.03, 0.26, 0.05, 0.06, "gold"); }
            if look % 2 == 0 { put_can(-1.0, 0.14, -0.6, 0.26, 0.24, "steel"); put_can(-1.0, 0.26, -0.6, 0.23, 0.02, "g1"); } else { put_box(-0.95, 0.2, -0.8, 0.46, 0.36, 0.36, "trim2", 0.03); put_box(-0.82, 0.48, -0.8, 0.3, 0.2, 0.28, "trim", 0.03); }
        }
    }
    end_model();
    name
}

// A floor without its rooms: what's walked on, the lift shafts, the stairs up from it, and the walls
fn storey_model(odd) {
    let name = "storey" + odd;
    if !model(name) { return name; }
    for s in 0..3 { put_box(slot_x(s), -0.08, -0.4, 2.82, 0.16, 1.5, "slab"); }
    put_box(0, -0.08, 0.62, 11.96, 0.1, 0.56, "glass"); put_box(0, -0.08, 0.92, 12.0, 0.2, 0.06, "trim", 0.02);
    for l in 0..2 {
        lit_bx(lift_x(l), 1.1, -1.12, 1.12, 2.2, 0.08, "shaft");
        for s in [-1, 1] { put_can(lift_x(l) + s * 0.4, 1.1, -1.0, 0.06, 2.2, "rail"); put_box(lift_x(l) + s * 0.555, 1.02, -0.4, 0.07, 2.2, 1.5, "slab"); }
    }
    lit_bx(5.3, 1.1, -1.12, 1.1, 2.2, 0.08, "stairback"); put_box(4.78, 1.02, -0.4, 0.07, 2.2, 1.5, "slab");
    for s in [-1, 1] { put_box(s * 5.9, 1.02, -0.25, 0.12, 2.2, 1.9, "slab"); }
    for i in 0..8 { let part = (i + 0.5) / 8.0; put_box(if odd == 0 { 4.94 + part * 0.76 } else { 5.7 - part * 0.76 }, 0.06 + part * 2.06, -0.55, 0.2, 0.12, 0.85, "stair", 0.02); }
    end_model();
    name
}

fn lift_model() {
    if !model("car") { return; }
    put_box(0, 0.05, -0.45, 0.92, 0.1, 0.95, "car", 0.03); put_box(0, 1.72, -0.45, 0.92, 0.12, 0.95, "car", 0.04);
    put_box(0, 0.9, -0.9, 0.9, 1.6, 0.05, "car2"); for s in [-1, 1] { put_box(s * 0.44, 0.9, -0.45, 0.05, 1.6, 0.92, "car"); }
    lit_bx(0, 1.65, -0.45, 0.5, 0.03, 0.4, "lampglow");
    end_model();
}

fn roof_model() {
    if !model("roof") { return; }
    put_box(0, -0.08, -0.15, 12.0, 0.18, 2.1, "slab"); put_box(0, 0.0, 0.92, 12.1, 0.3, 0.08, "trim", 0.03); put_box(0, 0.16, -1.15, 12.0, 0.4, 0.1, "trim2", 0.03);
    // A water tank, a little garden, and a crane that waits for the next floor
    for s in [-1, 1] { put_can(-4.6 + s * 0.4, 0.35, -0.5, 0.08, 0.7, "steel"); }
    put_can(-4.6, 1.1, -0.5, 1.2, 0.95, "g5"); put_can(-4.6, 1.7, -0.5, 1.3, 0.35, "g7", 0.05);
    for i in 0..3 { plant(-2.6 + i * 0.7, -0.6, 0.7 + (i % 2) * 0.25); }
    end_model();
}
fn crane_model() {
    if !model("crane") { return; }
    put_box(0, 0.15, 0, 0.8, 0.3, 0.8, "trim", 0.05); put_box(0, 1.7, 0, 0.26, 3.0, 0.26, "gold"); put_box(-1.0, 3.1, 0, 3.6, 0.24, 0.24, "gold", 0.03); put_box(0.75, 2.9, 0, 0.5, 0.5, 0.4, "steel", 0.05); solid_block(#{ x: 0, y: 3.4, z: 0, w: 0.16, h: 0.6, d: 0.16, color: "gold" });
    put_box(0.24, 2.6, 0.05, 0.4, 0.5, 0.45, "g0", 0.08);
    end_model();
}
fn dome_model() {
    if !model("dome") { return; }
    put_can(0, 0.5, -0.3, 4.4, 1.0, "trim"); put_can(0, 1.05, -0.3, 4.6, 0.14, "gold");
    for i in 0..5 { solid_can(#{ x: -1.6 + i * 0.8, y: 0.5, z: 1.55 - abs(i - 2) * 0.32, w: 0.5, h: 0.08, tilt: 90, color: "lampglow", look: "glow" }); }
    put_can(0, 1.35, -0.3, 0.5, 0.6, "steel");
    solid_can(#{ x: 0.35, y: 2.3, z: 0.1, w: 0.62, h: 2.1, top: 1.35, roll: 38, color: "scope" }); solid_can(#{ x: 0.98, y: 3.1, z: 0.1, w: 0.9, h: 0.14, roll: 38, color: "gold" }); solid_can(#{ x: -0.35, y: 1.42, z: 0.1, w: 0.4, h: 0.4, roll: 38, color: "gold" });
    end_model();
}
fn ground_model() {
    if !model("ground") { return; }
    solid_block(#{ x: 0, y: -0.36, z: -2.9, w: 44, h: 0.5, d: 9.4, color: "grass", look: "grass" });
    solid_block(#{ x: 0, y: -4.6, z: -2.6, w: 44, h: 8, d: 9.0, color: "dirt", look: "rock" });
    put_box(-14, -0.09, 0.75, 17, 0.16, 1.3, "path", 0.04); put_box(0, -0.2, -0.05, 12.1, 0.26, 2.5, "trim2", 0.04);
    for i in 0..6 { let x = [-9.5, 8.6, -13, 12, -17, 16][i]; solid_ball(#{ x: x, y: -0.4, z: -5.0, w: 9, h: [5.0, 6.0, 7.0, 5.4, 6, 7][i], d: 4, color: "hill", look: "grass" }); }
    for i in 0..6 { solid_tree(#{ x: [-7.4, 7.3, -10.4, 9.6, -13.5, 13][i], y: -0.12, z: [-1.6, -1.2, -2.2, -2.4, -1.4, -1.6][i], w: [2.0, 1.9, 2.4, 2.2, 2.2, 2.4][i], h: [3.4, 3.0, 4.0, 3.8, 3.6, 4.2][i], color: "leaves", trunk: "trunk", seed: i + 1 }); }
    end_model();
}

/* ---- Light through the day ---- */

fn dark_now() { let t = this.t; if t < 5.2 { 1.0 } else if t < 7.0 { (7.0 - t) / 1.8 } else if t < 18.0 { 0.0 } else if t < 20.5 { (t - 18.0) / 2.5 } else { 1.0 } }
fn blend(a, b, c, part) { if part < 0.5 { mix(a, b, part * 2.0) } else { mix(b, c, part * 2.0 - 1.0) } }
fn draw_sky() {
    let t = this.t;
    let top = "day1";
    let low = "day2";
    if t < 4.8 || t > 20.8 { top = "night1"; low = "night2"; }
    else if t < 7.6 { let part = (t - 4.8) / 2.8; top = blend("night1", "dawn1", "day1", part); low = blend("night2", "dawn2", "day2", part); }
    else if t > 16.8 { let part = (t - 16.8) / 4.0; top = blend("day1", "dusk1", "night1", part); low = blend("day2", "dusk2", "night2", part); }
    // (The higher up, the deeper the sky)
    let high = limit((this.look - 18.0) / 40.0, 0.0, 0.75);
    if high > 0.0 { top = mix(top, "space1", high); low = mix(low, "space2", high); }
    sky(top, low);
}

fn draw_goo(name, x, y, z, h, n, mood, wr, size) {
    let look = #{ name: name, x: x, y: y, z: z, w: size, h: size * 0.96, color: "g" + (n + 8) % 8, mood: mood };
    if n % 5 == 3 { look.eyes = "one"; }
    if wr != "" { look.wears = [wr]; }
    if h >= 0 && h < this.rooms.len() {
        let k = this.rooms[h].k;
        if k == "ice" { look.color = "icegoo"; look.wears = [if wr == "" { "scarf" } else { wr }]; }
        if k == "pent" { look.color = "king"; look.wears = ["crown", "cape"]; look.eyes = "slits"; look.w = size * 1.25; look.h = size * 1.2; }
    }
    solid_goo(look);
}
fn folk_look(h, n) { if h < 0 { n } else { this.rooms[h].look * 3 + n } }

fn draw_room(i, y) {
    let room = this.rooms[i];
    let x = slot_x(i % 3);
    let k = room.k;
    let look = switch k { "home" => room.look % 4, "lobby" => i % 3, "" => room.look % 2, _ => 0 };
    solid_model(room_model(if k == "" { "empty" } else { k }, look), #{ x: x, y: y, z: 0 });
    if k == "lobby" { if i == 1 { solid_goo(#{ name: "desk", x: x, y: y + 0.56, z: -0.95, w: 0.74, h: 0.76, color: "moss", mood: if this.t > 23.0 || this.t < 5.5 { "asleep" } else { "happy" }, wears: ["bow_tie"] }); } return; }
    if k == "" || room.shut > 0 { return; }
    let night = this.t > 22.4 || this.t < 6.4;
    let mood = if room.c < 35.0 { "sad" } else { "happy" };
    for n in 0..room.q.len() {
        if room.q[n] == 0 {
            let working = k == "office";
            this.draw_goo("r" + room.look + "-" + n, seat_x(i, n), y + 0.03, -0.2, i, room.look * 3 + n, if night { "asleep" } else { mood }, if working && n == 0 { "glasses" } else { "" }, 0.8);
        }
    }
    let j = 0;
    for g in room.g {
        if j > 4 { break; }
        // (In a spa they sit in the mud, and in a cinema they look up at the film)
        this.draw_goo("g" + g.id, x + [-0.8, 0.0, 0.8, -0.4, 0.42][j], y + if k == "spa" { 0.22 } else { 0.03 }, if k == "spa" { -0.45 } else { -0.12 - (j / 3) * 0.3 }, g.h, this.folk_look(g.h, g.n), if k == "spa" { "sleepy" } else { "joy" }, g.wr, 0.72);
        j += 1;
    }
}

fn draw_tower(low, high) {
    lift_model();
    let floors = this.floors;
    for f in max(low, 0)..min(high, floors) + 1 {
        let y = f * tall();
        solid_model(storey_model(f % 2), #{ x: 0, y: y, z: 0 });
        for s in 0..3 { this.draw_room(f * 3 + s, y); }
    }
    for l in 0..2 {
        let lift = this.lifts[l];
        if !lift.own { continue; }
        let shaken = if lift.stuck > 0.0 { wave(30.0, 0.0) * 0.03 } else { 0.0 };
        solid_model("car", #{ x: lift_x(l) + shaken, y: lift.y * tall(), z: 0 });
        // (Its cable, as far as the shaft goes)
        let top = lift.hi * tall() + 2.1;
        let from = lift.y * tall() + 1.8;
        if top > from { put_box(lift_x(l), (top + from) / 2.0, -0.6, 0.05, top - from, 0.05, "steel"); }
    }
    if high >= floors {
        let y = this.top_of();
        roof_model(); crane_model(); dome_model();
        solid_model("roof", #{ x: 0, y: y, z: 0 });
        if this.dome {
            solid_model("dome", #{ x: 1.2, y: y, z: 0 });
            solid_ball(#{ x: 1.2, y: y + 1.1, z: -0.3, w: 4.4, h: 4.6, d: 4.4, color: fade("dome", 0.28) });
        } else if this.can_grow() { solid_model("crane", #{ x: 3.4, y: y, z: -0.3, turn: wave(0.3, 0.0) * 8.0 }); }
    }
    for g in this.goos {
        let y = g.y * tall();
        if g.y < low - 0.6 || g.y > high + 0.6 { continue; }
        let mood = if g.st == "ride" || g.w < 8.0 { "happy" } else if g.w < 16.0 { "worried" } else { "angry" };
        if g.wr != "" && g.w < 8.0 && g.wr != "backpack" { mood = "joy"; }
        this.draw_goo("g" + g.id, g.x, y + 0.02 + if g.st == "ride" { 0.08 } else if g.st == "climb" { 0.12 } else { 0.0 }, g.z, g.h, this.folk_look(g.h, g.n), mood, g.wr, if g.st == "ride" { 0.56 } else { 0.76 });
    }
}

// Night: everything grows dark but the rooms where someone's up
fn draw_night(low, high) {
    let d = this.dark_now();
    if d <= 0.02 { return; }
    let deep = fade("dark", d * 0.62);
    let left = screen_x(-5.96);
    let right = screen_x(5.96);
    let top = this.screen_y(this.top_of());
    plain_rect(-2.0, -1.0, left + 2.0, 4.0, deep);
    plain_rect(right, -1.0, 3.0 - right, 4.0, deep);
    if top > -1.0 {
        plain_rect(left, -1.0, right - left, top + 1.0, deep);
        // Stars over the roof
        for i in 0..18 { let y = top - 0.12 - (i * 37 % 100) * 0.009; if y > 0.0 { let size = 0.004 + (i % 3) * 0.0022; plain_oval((i * 61 % 100) * 0.01, y, size, size, fade("moon", d * (0.75 + wave(1.5, i * 1.0) * 0.25))); } }
        if top > 0.5 { glow(0.12, top - 0.42, 0.17, 0.17, 0.05, fade("moon", d * 0.4)); plain_oval(0.15, top - 0.39, 0.11, 0.11, fade("moon", d)); plain_oval(0.18, top - 0.37, 0.025, 0.025, fade("night2", d * 0.16)); plain_oval(0.21, top - 0.335, 0.018, 0.018, fade("night2", d * 0.16)); }
    }
    let late = this.t > 22.4 || this.t < 6.0;
    for f in max(low, 0)..min(high, this.floors) + 1 {
        let y0 = this.screen_y(f * tall() + 2.06);
        let y1 = this.screen_y(f * tall() - 0.16);
        for s in 0..3 {
            let room = this.rooms[f * 3 + s];
            let lit = room.k == "lobby" || room.g.len() > 0;
            if !lit && !late { for q in room.q { if q == 0 { lit = true; } } }
            let x0 = screen_x(slot_x(s) - 1.38);
            let w = 2.76 / wide();
            if lit && room.shut == 0 {
                plain_rect(x0, y0, w, y1 - y0, fade("warm", d * 0.13));
                glow(x0 + w * 0.2, y0 + 0.01, w * 0.6, (y1 - y0) * 0.6, 0.05, fade("lampglow", d * 0.24));
            } else { plain_rect(x0, y0, w, y1 - y0, deep); }
        }
        for l in 0..2 { plain_rect(screen_x(lift_x(l) - 0.57), y0, 1.14 / wide(), y1 - y0, fade("dark", d * 0.34)); }
        plain_rect(screen_x(4.73), y0, right - screen_x(4.73), y1 - y0, fade("dark", d * 0.34));
    }
    if this.dome && high >= this.floors { let y = this.screen_y(this.top_of() + 1.6); glow(0.42, y - 0.17, 0.36, 0.3, 0.12, fade("lampglow", d * 0.4)); }
    if low < 1 { let y = this.screen_y(-0.16); plain_rect(left, y, right - left, 3.0 - y, deep); }
}

// Marks on the tower: where to build, who's unhappy, and what's closed
fn draw_marks(low, high) {
    for f in max(low, 1)..min(high, this.floors) + 1 {
        let y = this.screen_y(f * tall() + 1.05);
        if y < 0.2 || y > 1.45 { continue; }
        for s in 0..3 {
            let i = f * 3 + s;
            let room = this.rooms[i];
            let x = screen_x(slot_x(s));
            if room.k == "" {
                let size = 0.062 * (1.0 + wave(2.6, i * 0.7) * 0.07);
                plain_oval(x - size / 2.0 - 0.006, y - size / 2.0 - 0.006, size + 0.012, size + 0.012, "light");
                oval(x - size / 2.0, y - size / 2.0, size, size, "build");
                plain_rect(x - size * 0.28, y - 0.005, size * 0.56, 0.01, "light"); plain_rect(x - 0.005, y - size * 0.28, 0.01, size * 0.56, "light");
            } else if room.shut > 0 {
                rect(x - 0.075, y - 0.028, 0.15, 0.056, 0.02, "g7"); text("Closed", x, y + 0.001, 0.034, "light");
            } else if room.c < 38.0 && room.q.len() > 0 {
                let up = y - 0.062;
                plain_oval(x + 0.05, up, 0.052, 0.052, "light");
                goo(#{ name: "face" + i, x: x + 0.054, y: up + 0.004, size: 0.044, color: "g3", mood: if room.c < 26.0 { "angry" } else { "worried" }, body: false, loose: 0 });
            }
        }
        for l in 0..2 {
            let lift = this.lifts[l];
            let x = screen_x(lift_x(l));
            if !lift.own || lift.hi < f { if f == 1 || (lift.own && f == lift.hi + 1) { picture("lift", x - 0.026, y - 0.036, 0.052, 0.072, "light", 0); plain_oval(x + 0.008, y + 0.012, 0.03, 0.03, "build"); text("+", x + 0.023, y + 0.026, 0.034, "light"); } }
        }
    }
    for l in 0..2 {
        let lift = this.lifts[l];
        if !lift.own { continue; }
        let x = screen_x(lift_x(l));
        let y = this.screen_y(lift.y * tall() + 2.0);
        if lift.stuck > 0.0 { let b = 0.07 + wave(6.0, 0.0) * 0.006; oval(x - b / 2.0, y - b / 2.0, b, b, "g7"); text("!", x, y + 0.002, 0.056, "light"); }
        else if lift.rush > 0.0 { sign("bolt", x - 0.025, y - 0.03, 0.05, 0.05, "gold"); }
    }
    if this.keys && this.sheet == "" && this.cur[1] <= this.floors + 1 {
        let c = this.cur[0];
        let y0 = this.screen_y(this.cur[1] * tall() + 2.1);
        let w = (if c % 2 == 0 { 2.8 } else { 1.12 }) / wide();
        let x = screen_x(if c % 2 == 0 { slot_x(c / 2) } else { lift_x(c / 2) });
        if this.cur[1] > this.floors { x = 0.5; w = 0.96; }
        frame(x - w / 2.0, y0, w, 0.186, 0.02, 0.012, "light"); frame(x - w / 2.0 + 0.002, y0 + 0.002, w - 0.004, 0.182, 0.02, 0.007, "button");
    }
}

fn coins_text(n, x, y, size, color) { picture("coin", x, y - size * 0.55, size * 1.1, size * 1.1, "light", 0); text_left(short(n), x + size * 1.32, y + 0.001, size, color); }

fn draw_top() {
    rect(0.03, 0.025, 0.27, 0.085, 0.042, "shade");
    coins_text(this.coins, 0.048, 0.069, 0.05, "light");
    rect(0.317, 0.03, 0.31, 0.075, 0.037, fade("shade", 0.8));
    draw_rank(this.star, 5, 0.36, 0.068, 0.056);
    rect(0.655, 0.025, 0.315, 0.085, 0.042, "shade");
    let day = this.t > 6.0 && this.t < 19.0;
    sign(if day { "sun" } else { "moon" }, 0.668, 0.041, 0.053, 0.053, if day { "sun" } else { "moon" });
    text(hour_words(this.t), 0.79, 0.069, 0.044, "light");
    // How everyone feels
    let c = this.cheer();
    goo(#{ name: "cheer", x: 0.885, y: 0.036, size: 0.062, color: if c > 55 { "g2" } else if c > 38 { "g3" } else { "g7" }, mood: if c > 72 { "joy" } else if c > 50 { "happy" } else if c > 35 { "worried" } else { "sad" } });
    // What to do next
    let goal = this.goal_now();
    draw_goal_card(goal, this.goal_at(goal), this.goal, 0.122, "flower");
    this.draw_note(0.222);
}

fn draw_bar() {
    for b in this.bar() {
        let down = if pressing(b.id) { 0.004 } else { 0.0 };
        let on = b.id != "floor" || this.can_grow() || (this.star == 4 && this.floors >= 20 && !this.dome);
        rect(b.x + down, b.y + down, b.w - down * 2.0, b.h - down * 2.0, 0.036, if !on { "off" } else if b.id == "floor" { "build" } else if b.id == "lifts" { "liftc" } else if this.fast { "good" } else { "button" });
        let mid = b.y + b.h / 2.0;
        switch b.id {
            "floor" => {
                let dome = !this.can_grow() && on;
                if on { text(if dome { "Observatory" } else { "New Floor" }, b.x + b.w / 2.0, mid - 0.024, 0.047, "light"); let price = if dome { dome_cost() } else { this.floor_cost() }; coins_text(price, b.x + b.w / 2.0 - 0.055, mid + 0.028, 0.04, "light"); }
                else { text("Next star", b.x + b.w / 2.0, mid - 0.024, 0.042, "light"); text("opens more floors", b.x + b.w / 2.0, mid + 0.024, 0.034, "light"); }
            }
            "lifts" => { picture("lift", b.x + 0.035, mid - 0.037, 0.055, 0.074, "light", 0); text("Lifts", b.x + 0.19, mid, 0.047, "light"); }
            _ => { for i in 0..if this.fast { 3 } else { 2 } { triangle_right(b.x + 0.048 + i * 0.036, mid, 0.046); } }
        }
    }
}
fn triangle_right(x, y, size) { sign("arrow", x - 0.012, y - size / 2.0, size, size, "light"); }

fn draw_icon(name, x, y, size) {
    if ["flower", "gem", "drop", "crown"].contains(name) { sign(name, x, y, size, size, switch name { "flower" => "rose", "gem" => "g0", "drop" => "mud", _ => "gold" }); }
    else { picture(name, x, y, size, size, "light", 0); }
}

fn draw_sheet() {
    let top = this.sheet_top();
    let spots = this.spots();
    rect(0.012, top, 0.976, 1.594 - top, 0.05, "trim");
    rect(0.022, top + 0.01, 0.956, 1.574 - top, 0.042, "panel");
    let title = "";
    if this.sheet == "build" { title = "Floor " + (this.pick / 3) + ": build a room"; }
    else if this.sheet == "lifts" { title = "Lifts"; }
    else { title = content(this.rooms[this.pick].k).name; }
    text_left(title, if this.sheet == "room" { 0.165 } else { 0.055 }, top + 0.058, 0.052, "ink");
    for b in spots {
        if b.id == "close" { rect(b.x + 0.015, b.y + 0.008, 0.09, 0.074, 0.03, "faint"); sign("cross", b.x + 0.04, b.y + 0.025, 0.04, 0.04, "ink"); continue; }
        let at = b.id.split(" ");
        switch at[0] {
            "make" => {
                let about = content(at[1]);
                let open = about.star <= this.star;
                let price = this.cost_of(at[1]);
                rect(b.x, b.y, b.w, b.h, 0.026, if open { "light" } else { "faint" });
                draw_icon(about.icon, b.x + 0.024, b.y + 0.014, 0.076);
                if open {
                    // How well it would go here
                    let n = this.fit(this.pick, at[1]).n;
                    goo(#{ name: "fit " + at[1], x: b.x + b.w - 0.09, y: b.y + 0.022, size: 0.066, color: if n > 72.0 { "g2" } else if n > 58.0 { "g6" } else { "g7" }, mood: if n > 72.0 { "joy" } else if n > 58.0 { "happy" } else { "sad" } });
                    text(about.name, b.x + b.w / 2.0, b.y + 0.118, fits(about.name, b.w - 0.02, 0.037), "ink");
                    coins_text(price, b.x + b.w / 2.0 - 0.045, b.y + 0.157, 0.036, if price <= this.coins { "good" } else { "bad" });
                } else {
                    text(about.name, b.x + b.w / 2.0, b.y + 0.118, fits(about.name, b.w - 0.02, 0.037), "off");
                    sign("star", b.x + b.w / 2.0 - 0.034, b.y + 0.14, 0.034, 0.034, "gold"); text_left("" + about.star, b.x + b.w / 2.0 + 0.006, b.y + 0.158, 0.034, "off");
                }
            }
            "buy" => { let cost = lift_cost(parse_int(at[1])); let on = cost <= this.coins; rect(b.x, b.y, b.w, b.h, 0.036, if on { "liftc" } else { "off" }); text("Add this lift", b.x + b.w / 2.0, b.y + 0.06, 0.05, "light"); coins_text(cost, b.x + b.w / 2.0 - 0.06, b.y + 0.122, 0.044, "light"); }
            "reach" | "faster" | "bigger" => {
                let l = parse_int(at[1]);
                let lift = this.lifts[l];
                let done = switch at[0] { "reach" => lift.hi >= this.floors, "faster" => lift.fast > 2, _ => lift.big > 1 };
                let cost = if done { 0 } else { switch at[0] { "reach" => this.reach_cost(l), "faster" => this.fast_cost(l), _ => this.big_cost(l) } };
                rect(b.x, b.y, b.w, b.h, 0.03, "faint");
                let mid = b.x + b.w / 2.0;
                switch at[0] { "reach" => sign("arrow", mid - 0.03, b.y + 0.012, 0.06, 0.06, "good", -90), "faster" => sign("bolt", mid - 0.03, b.y + 0.012, 0.06, 0.06, "gold"), _ => goo(#{ x: mid - 0.034, y: b.y + 0.01, size: 0.066, color: "g0" }) }
                text(switch at[0] { "reach" => "To floor " + this.floors, "faster" => "Faster", _ => "Holds " + (this.lift_room(lift) + if done { 0 } else { 2 }) }, mid, b.y + 0.1, 0.038, "ink");
                rect(b.x + 0.014, b.y + 0.132, b.w - 0.028, 0.064, 0.024, if done { "line" } else if cost <= this.coins { "liftc" } else { "off" });
                if done { sign("check", mid - 0.02, b.y + 0.144, 0.04, 0.04, "good"); } else { coins_text(cost, mid - 0.055, b.y + 0.165, 0.038, "light"); }
            }
            "clear" => { rect(b.x, b.y, b.w, b.h, 0.034, "off"); let back = (this.cost_of(this.rooms[this.pick].k) * 0.6).to_int(); text_left("Clear room", b.x + 0.03, b.y + 0.056, 0.042, "light"); text_left("+", b.x + 0.29, b.y + 0.056, 0.042, "light"); coins_text(back, b.x + 0.325, b.y + 0.057, 0.042, "light"); }
            _ => {}
        }
    }
    if this.sheet == "lifts" {
        for l in 0..2 { let y = top + 0.11 + l * 0.235; rect(0.045, y + 0.01, 0.13, 0.19, 0.03, "shaft"); picture("lift", 0.075, y + 0.025, 0.07, 0.1, "light", 0); text("Lift " + (l + 1), 0.11, y + 0.165, 0.036, "light"); }
    }
    if this.sheet == "room" {
        let room = this.rooms[this.pick];
        let about = content(room.k);
        let fits_here = this.fit(this.pick, room.k);
        draw_icon(about.icon, 0.055, top + 0.022, 0.085);
        text_left(about.about, 0.055, top + 0.132, fits(about.about, 0.88, 0.037), "ink");
        goo(#{ name: "tenant", x: 0.05, y: top + 0.165, size: 0.13, color: if room.k == "pent" { "king" } else if room.k == "ice" { "icegoo" } else { "g" + room.look * 3 % 8 }, mood: if room.shut > 0 { "asleep" } else if room.c > 74.0 { "joy" } else if room.c > 48.0 { "happy" } else if room.c > 30.0 { "worried" } else { "angry" } });
        dent(0.21, top + 0.18, 0.5, 0.04, 0.02, "line"); rect(0.21, top + 0.18, max(0.5 * room.c / 100.0, 0.04), 0.04, 0.02, if room.c > 55.0 { "good" } else if room.c > 35.0 { "build" } else { "bad" });
        text_left("Cheer " + room.c.to_int(), 0.73, top + 0.202, 0.038, "ink");
        let says = if room.shut > 0 { "Closed for a day. Opens in the morning" } else if room.why != "" { room.why } else if fits_here.good != "" { fits_here.good } else { "Happy here" };
        text_left(says, 0.21, top + 0.262, fits(says, 0.72, 0.042), if room.why != "" { "bad" } else { "good" });
        if room.got > 0 { text_left("Today", 0.6, 1.507, 0.038, "ink"); coins_text(room.got, 0.72, 1.507, 0.042, "ink"); }
    }
    // The room it's about
    if this.sheet != "lifts" { let y = this.screen_y(this.pick / 3 * tall() + 2.08); let x = screen_x(slot_x(this.pick % 3) - 1.4); frame(x, y, 2.8 / wide(), 0.18, 0.012, 0.01 + wave(4.0, 0.0) * 0.002, "gold"); }
}

fn draw() {
    this.draw_sky();
    camera_flat(0, this.look + 2.7, 14, 0, this.look, 0, wide());
    // (A little past the view each way, for full screen)
    let low = ((this.look - 11.0) / tall()).floor().to_int();
    let high = ((this.look + 10.0) / tall()).ceiling().to_int();
    if this.look < 16.0 { ground_model(); solid_model("ground", #{ x: 0, y: 0, z: 0 }); }
    this.draw_tower(low, high);
    this.draw_night(low, high);
    this.draw_marks(low, high);
    this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.away != () {
        this.draw_welcome("moss");
        return;
    }
    if this.sheet == "" { this.draw_bar(); this.draw_caller_button(0.884, 0.25); this.draw_caller(); } else { this.draw_sheet(); }
}

/* ---- A demo ---- */

// A tower with some floors already gets higher, room by room, each where it's happiest

fn watch_start() { this.watch_set(0); this.told = content("tale").keys(); this.coins = 9000 + random(6000); this.fast = true; }
fn next_press() {
    if this.asking() { return this.watch_answer(); }
    if this.sheet == "build" {
        let best = "close"; let most = 0.0;
        for k in this.cards() {
            let about = content(k);
            if about.star > this.star || (about.one == true && this.count_of(k) > 0) || this.cost_of(k) > this.coins { continue; }
            let n = this.fit(this.pick, k).n - this.count_of(k) * 9.0;
            if n > most { most = n; best = "make " + k; }
        }
        return #{ act: ["spot", best], aim: 1.1 };
    }
    if this.sheet == "room" { return #{ act: ["spot", "close"], aim: 1.4 }; }
    let next = this.from_plan();
    if next != () { return next; }
    if this.sheet != "" { return ["spot", "close"]; }
    if this.caller != () { return ["spot", "caller"]; }
    for i in 3..this.rooms.len() { if this.rooms[i].k == "" { return this.watch_room(i); } }
    this.acts += 1;
    if this.acts > 9 { return "next"; }
    if this.acts % 3 == 0 {
        let l = this.acts / 3 % 2;
        this.plan = if this.lifts[l].hi < this.floors { ["lifts", "reach " + l, "close"] } else { ["lifts", "faster " + l, "close"] };
        return this.from_plan();
    }
    if this.acts % 3 == 2 { return this.watch_room(3 + random(6)); }
    if this.can_grow() { ["spot", "floor"] } else { "next" }
}
// A tap on a room, or a drag that brings its floor into view first
fn watch_room(i) {
    let y = this.screen_y(i / 3 * tall() + 1.0);
    if y > 0.3 && y < 1.35 { return ["press", screen_x(slot_x(i % 3)), y]; }
    ["pull", 0.93, 0.8, 0.93, limit(0.8 + (0.75 - y), 0.3, 1.3)]
}
