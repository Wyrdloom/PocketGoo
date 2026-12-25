// Goo Excavator. `ground` is rows of 10 squares: 0 open, 1 to 4 ground that's harder the higher it is, 5 a boulder, 6 a loose
// stone, 7 water, 8 gas, 9 a wall, 10 a door, 11 embers, and 12 sand. `ore` has what's in the same squares: 0 nothing, 1 to 4
// gems, 7 a painted tile, 8 a key, and 9 the piece or the treasure. The machine is at square `x`, `y`, and row -1 is the grass
// at the top. It goes from square to square, `to` being the one it's on its way to, or ().
// The sites in `content` are written as letters: . ground with a gem now and then, - ground without, _ open, O a boulder, o a
// loose stone, ~ water, s sand, * gas, # a wall, D a door, ^ embers, 1 to 4 a gem, T a tile, K the key, P the piece, and
// small letters for things lying in the open: g a gem, t, k, and p. After them, sites are made here and never end.
// `phase` is "dig", "won", or "map". `stars` has 0 to 3 for each site, and `tiles` which of its two tiles are home (1, 2, or 3).

fn start(puzzle) {
    let game = #{ site: 1, coins: 0, drill: 0, hold: 0, engine: 0, battery: 0, trips: 0, stars: [], tiles: [], reached: 1, before: "dig", talk: [], said: 0, quiet: 1.0, told: [], won: 0, fresh: false };
    game.stars.pad(8, 0);
    game.tiles.pad(8, 0);
    game.build();
    game.tell("site1");
    game
}

// A game kept from before the eight sites: coins and upgrades stay, what's in the hold is sold, and each site finished
// then counts as one here. The last one is left, as the story ends there.
fn catch_up() {
    if this.stars != () { return; }
    for n in this.cargo { this.coins += worth(n); }
    if this.chest { this.coins += this.prize(); }
    let next = this.site + if this.phase == "won" || this.chest { 1 } else { 0 };
    this.stars = []; this.stars.pad(8, 0); this.tiles = []; this.tiles.pad(8, 0);
    for i in 0..min(next - 1, 7) { this.stars[i] = 1; }
    this.reached = next; this.site = min(next, 8); this.before = "dig"; this.told = []; this.talk = []; this.said = 0; this.quiet = 1.0; this.won = 0; this.fresh = false;
    this.build();
    this.tell("site" + this.site);
    if next > 1 { this.talk = content("tale").kept + this.talk; }
}

/* ---- The tale ---- */

// (A line can't be tapped away in its first moment)
fn hush() { this.talk = []; sound("page"); }

fn wide() { 10 }
fn worth(n) { [0, 10, 25, 60, 150, 0, 0, 0, 0, 0][n] }
fn prize() { 50 + this.site * 50 }
fn room() { 6 + this.hold * 4 }
fn charge() { 24.0 + this.battery * 12.0 }
fn pace() { 3.6 + this.engine * 0.7 }
fn dig_time(kind) { [0.0, 0.2, 0.42, 0.85, 1.6, 0.0, 2.4, 0.0, 0.0, 0.0, 0.0, 0.9, 0.14][kind] / (1.0 + this.drill * 0.55) }
fn pieces() { let n = 0; for s in this.stars { if s > 0 { n += 1; } } n }

/* ---- Sites ---- */

fn play_site(n) { this.site = n; this.build(); this.tell("site" + min(n, 9)); }

fn build() {
    this.phase = "dig"; this.x = 4.0; this.y = -1.0; this.to = (); this.way = [1, 0]; this.cargo = []; this.left = this.charge(); this.chest = false; this.time = 0.0; this.wait = 0.0; this.dug = 0.0; this.digging = false; this.stick_up(); this.shown = -1.0;
    this.bag = []; this.marks = [(), ()]; this.key = false; this.drops = []; this.fuses = []; this.tick = 0.0; this.hurt = 0.0; this.nag = 0.0;
    this.ground = []; this.ore = [];
    let made = content("sites");
    if this.site > made.len() { this.make_up(); return; }
    let one = made[this.site - 1];
    this.name = one.name;
    this.dark = one.dark == true;
    let high = one.rows.len();
    let tile = 0;
    for r in 0..high {
        let row = [];
        let own = [];
        for c in 0..wide() {
            let kind = limit((r * one.hard / high + random() * 1.1 - 0.15).floor().to_int() + 1, 1, 4);
            let ore = 0;
            let gem = limit((r / 9.0 + random() * 1.3).floor().to_int() + 1, 1, 4);
            let sign = one.rows[r][c];
            switch sign {
                '.' => if random() < 0.15 { ore = gem; },
                '-' => {},
                '_' => kind = 0,
                'g' => { kind = 0; ore = gem; }
                'O' => kind = 5,
                'o' => kind = 6,
                '~' => kind = 7,
                '*' => kind = 8,
                '#' => kind = 9,
                'D' => kind = 10,
                '^' => kind = 11,
                's' => kind = 12,
                'T' | 't' => {
                    if sign == 't' { kind = 0; }
                    // (One that's home already isn't there again)
                    if (this.tiles[this.site - 1] & (1 << tile)) == 0 { ore = 7; this.marks[tile] = [c, r]; }
                    tile += 1;
                }
                'K' | 'k' => { if sign == 'k' { kind = 0; } ore = 8; }
                'P' | 'p' => { if sign == 'p' { kind = 0; } ore = 9; this.goal = [c, r]; }
                _ => ore = parse_int("" + sign)
            }
            row.push(kind);
            own.push(ore);
        }
        this.ground.push(row);
        this.ore.push(own);
    }
}

// A site past the ones in `content`, with a bit of everything
fn make_up() {
    this.name = "Far Hills";
    this.dark = false;
    let high = min(20 + this.site * 8, 60);
    for r in 0..high {
        let row = [];
        let own = [];
        let deep = r * 1.0 / high;
        for c in 0..wide() {
            let n = deep * 3.3 + random() * 1.1 - 0.15 + min(this.site * 0.06, 0.6);
            let kind = limit(n.floor().to_int() + 1, 1, 4);
            if r > 2 && r < high - 2 { let odd = random(); if odd < 0.05 { kind = 5; } else if odd < 0.09 { kind = 6; } else if odd < 0.1 { kind = 8; } }
            row.push(kind);
            own.push(if kind > 4 || r == 0 || random() > 0.17 { 0 } else { limit((r / 9.0 + random() * 1.3).floor().to_int() + 1, 1, 4) });
        }
        this.ground.push(row);
        this.ore.push(own);
    }
    // Springs and patches of sand
    for i in 0..high / 9 {
        let r = 4 + i * 9 + random(4);
        let c = random(7);
        let kind = if random() < 0.5 { 7 } else { 12 };
        if r + 1 < high - 2 { for a in 0..2 { for b in 0..3 { this.ground[r + a][c + b] = kind; this.ore[r + a][c + b] = 0; } } }
    }
    this.goal = [random(8) + 1, high - 1];
    this.ore[high - 1][this.goal[0]] = 9;
}

/* ---- Steering ---- */

fn on_press(x, y) { if this.phase != "dig" { return false; } this.stick_down(x, y); true }

fn on_move(x, y) {
    this.stick_move(x, y);
    true
}

fn on_release(x, y) { this.stick_up(); true }

fn upgrades() { ["drill", "hold", "engine", "battery"] }
fn price(id) { if this[id] >= 6 { 0 } else { let first = switch id { "drill" => 80, "hold" => 50, "engine" => 60, _ => 50 }; price_by_steps(first, this[id]) } }
fn at_top() { this.phase == "dig" && this.y < -0.6 }
fn stops() { let list = map_places(8, 0.2, 0.62, 0.6, 0.56); list.reverse(); list }

fn map() { let names = []; for m in content("sites") { names.push(m.name); } #{ each: "Site", places: stops(), names: names, stars: this.stars, reached: this.reached, now: this.site, size: 0.12, far: "Far Hills, " + this.reached, far_says: "Site " + this.reached + ", Far Hills", back_says: "Back to site " + this.site } }
fn spots() {
    this.catch_up();
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.map()); }
    if this.phase == "won" { return if this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.36, y: 1.36, w: 0.55, h: 0.13, label: "Site " + (this.site + 1) }, #{ id: "map", x: 0.09, y: 1.36, w: 0.23, h: 0.13, label: "Map of sites" }] }; }
    if !this.at_top() { return []; }
    let all = [];
    for i in 0..4 { let id = upgrades()[i]; all.push(#{ id: id, x: 0.03 + i * 0.238, y: 1.23, w: 0.226, h: 0.29, label: named(id) + ", " + counted(this.price(id), "coin") }); }
    all.push(#{ id: "map", x: 0.03, y: 0.125, w: 0.13, h: 0.13, label: "Map of sites" });
    all
}

fn named(id) { switch id { "drill" => "Drill", "hold" => "Hold", "engine" => "Engine", _ => "Battery" } }

fn on_key(key) {
    if this.talking() { if key == " " { this.go_on(); return "keep"; } if key == "r" || key == "2" || key == "Escape" { this.hush(); return "keep"; } return false; }
    if key == "m" { return if this.phase == "map" { this.on_spot("close") } else if this.at_top() || this.phase == "won" && this.wait <= 0.0 { this.on_spot("map") } else { false }; }
    if ["1", "2", "3", "4"].contains(key) && this.at_top() { this.on_spot(upgrades()[parse_int(key) - 1]) } else { false }
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "on" { sound("tap"); this.play_site(this.site + 1); return "fresh"; }
    if id == "map" { sound("tap"); this.before = this.phase; this.phase = "map"; this.stick_up(); return "keep"; }
    if id == "close" { sound("tap"); this.phase = this.before; return "keep"; }
    if this.phase == "map" { let n = map_choice(this.map(), id); if n < 1 { return false; } sound("tap"); this.play_site(n); return "fresh"; }
    let cost = this.price(id);
    let x = 0.143 + upgrades().index_of(id) * 0.238;
    if this[id] >= 6 { sound("no"); return false; }
    if this.coins < cost { sound("no"); rise("Need " + (cost - this.coins) + " more", limit(x, 0.17, 0.83), 1.2, 0.045, "light"); return "keep"; }
    this.coins -= cost;
    this[id] += 1;
    this.left = this.charge();
    sound("buy");
    burst(x, 1.33, "gold", 14);
    true
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.time += seconds;
    this.quiet += seconds;
    if demo() && this.demo_dig(seconds) { this.wait = max(this.wait - seconds, 0.0); return true; }
    if this.talking() { return true; }
    this.wait = max(this.wait - seconds, 0.0);
    this.hurt = max(this.hurt - seconds, 0.0);
    this.nag = max(this.nag - seconds, 0.0);
    if this.phase != "dig" { return true; }
    seconds = min(seconds, 0.05);
    // It goes one way at a time, the one that's pushed most
    let push = if demo() && !this.demo_ready() { [0.0, 0.0] } else { this.steer() };
    let dx = push[0];
    let dy = push[1];
    this.digging = false;
    if this.to == () && max(abs(dx), abs(dy)) > 0.25 {
        let way = if abs(dx) > abs(dy) { [if dx > 0.0 { 1 } else { -1 }, 0] } else { [0, if dy > 0.0 { 1 } else { -1 }] };
        if way != this.way { this.dug = 0.0; this.way = way; }
        let c = this.x.round().to_int() + way[0];
        let r = this.y.round().to_int() + way[1];
        if c >= 0 && c < wide() && r >= -1 && r < this.ground.len() {
            let kind = if r < 0 { 0 } else { this.ground[r][c] };
            if kind == 0 || kind == 7 { this.to = [c, r]; }
            else if kind == 8 { this.light(c, r, 1.3); }
            else if kind == 10 {
                if this.key { this.ground[r][c] = 0; sound("open"); let p = this.seen(c, r); burst(p[0], p[1], "gold", 16); rise("Open!", limit(p[0], 0.15, 0.85), p[1] - 0.06, 0.06, "gold"); }
                else if this.nag <= 0.0 { this.nag = 1.2; sound("no"); let p = this.seen(c, r); rise("Locked", limit(p[0], 0.15, 0.85), p[1] - 0.06, 0.055, "light"); }
            }
            else if kind != 5 && kind != 9 {
                this.digging = true;
                this.dug += seconds / this.dig_time(kind);
                if random() < 0.35 { sound("dig"); let p = this.seen(this.x + way[0] * 0.55, this.y + way[1] * 0.55); burst(p[0], p[1], dust(kind), 2); }
                if this.dug >= 1.0 { this.dug = 0.0; this.ground[r][c] = 0; this.to = [c, r]; let p = this.seen(c, r); burst(p[0], p[1], dust(kind), 10); if kind == 11 { this.harm(7.0, "Hot!", "hot"); } }
            }
        }
    }
    let wet = this.wet();
    if this.to != () {
        let by = this.pace() * seconds * if wet { 0.55 } else { 1.0 };
        let far = distance(this.x, this.y, this.to[0], this.to[1]);
        if far <= by { this.x = this.to[0] * 1.0; this.y = this.to[1] * 1.0; this.to = (); this.reach(); }
        else { this.x += (this.to[0] - this.x) / far * by; this.y += (this.to[1] - this.y) / far * by; }
    }
    if this.phase != "dig" { return true; }
    this.move_ground(seconds);
    if this.y > -0.5 {
        this.left -= seconds * if wet { 2.0 } else { 1.0 };
        if this.left <= 0.0 { this.tow(); }
    } else { this.left = min(this.left + seconds * this.charge(), this.charge()); }
    this.shown += (this.y - this.shown) * min(seconds * 5.0, 1.0);
    true
}

fn dust(kind) { if kind < 5 { "dirt" + kind } else { switch kind { 6 => "stone", 11 => "ember", 12 => "sand", _ => "boulder" } } }

fn wet() { let r = this.y.round().to_int(); r >= 0 && this.ground[r][this.x.round().to_int()] == 7 }

fn harm(much, says, noise) {
    this.left -= much; this.hurt = 0.9;
    sound(noise); shake(0.45);
    let p = this.seen(this.x, this.y);
    rise(says, limit(p[0], 0.17, 0.83), p[1] - 0.1, 0.07, "light");
}

/* ---- A demo ---- */

// Goes from site to site, from the third on, with what somebody there would have bought
fn demo_dig(seconds) {
    if this.auto == () {
        this.auto = #{ t: 0.0, on: "", way: [], buy: "" };
        this.talk = []; this.told = []; this.stars = [3, 3, 0, 0, 0, 0, 0, 0]; this.tiles = [3, 3, 0, 0, 0, 0, 0, 0]; this.reached = 3; this.coins = 90; this.trips = 5;
        for id in upgrades() { this[id] = 1; }
        this.play_site(3); this.hush();
    }
    let on = if this.talking() { "talk" + this.said } else if this.phase == "dig" && this.at_top() { "top" } else { this.phase };
    if this.auto.on != on { this.auto.on = on; this.auto.t = 0.0; }
    this.auto.t += seconds;
    if this.talking() { if this.auto.t > 2.4 { this.go_on(); } return true; }
    if this.phase == "won" { if this.auto.t > 4.0 { if this.site >= 8 { this.auto = (); } else { this.on_spot("on"); this.auto.way = []; } } return true; }
    if this.to != () { return false; }
    if this.at_top() {
        // At the grass it's charged, and buys what it has least of
        this.auto.way = [];
        if this.auto.buy != "" { if this.auto.t > 1.2 { this.on_spot(this.auto.buy); this.auto.buy = ""; this.auto.t = 0.0; } this.demo_steer(0.0, 0.0); return true; }
        let least = "";
        for id in ["drill", "battery", "hold", "engine"] { if this[id] < 6 && (least == "" || this[id] < this[least]) { least = id; } }
        if least != "" && this.price(least) <= this.coins { this.auto.buy = least; this.auto.t = 0.0; return true; }
        if this.left < this.charge() || this.auto.t < 0.8 { this.demo_steer(0.0, 0.0); return false; }
    }
    // Gas that's lit is waited for two squares away
    let hot = false; let c = this.x.round().to_int(); let r = this.y.round().to_int();
    if this.fuses.len() > 0 { for f in this.fuses { if max(abs(f.c - c), abs(f.r - r)) < 2 { hot = true; } } if !hot { this.demo_steer(0.0, 0.0); this.auto.way = []; return false; } }
    if this.auto.way.len() > 0 && this.auto.way[0] == [c, r] { this.auto.way.remove(0); }
    let next = if this.auto.way.len() > 0 { this.auto.way[0] } else { () };
    if next == () || hot && !(this.auto.fled ?? false) || abs(next[0] - c) + abs(next[1] - r) != 1 { this.auto.way = this.demo_way(c, r, hot); this.auto.fled = hot; if this.auto.way.len() == 0 { this.demo_steer(0.0, 0.0); return false; } next = this.auto.way[0]; }
    if !hot { this.auto.fled = false; }
    this.demo_steer((next[0] - c) * 1.0, (next[1] - r) * 1.0);
    false
}
// Whether the thumb is pushed the way it means to go: one way at a time, so a turn is made before the next square
fn demo_ready() {
    if this.auto.way.len() == 0 { return false; }
    let dx = this.auto.way[0][0] - this.x.round().to_int(); let dy = this.auto.way[0][1] - this.y.round().to_int(); let p = this.pull;
    if dx != 0 { p[0] * dx > abs(p[1]) } else { p[1] * dy > abs(p[0]) }
}
// Whether a square is beside gas that's lit
fn demo_hot(c, r) { for f in this.fuses { if max(abs(f.c - c), abs(f.r - r)) < 2 { return true; } } false }
// The way to what's most worth the time and can be brought home on what's left of the battery, or home
fn demo_way(c, r, hot) {
    let high = this.ground.len(); let slow = 1.0 + this.drill * 0.55; let walk = 1.0 / this.pace(); let cost = [];
    for kind in 0..13 { cost.push(walk + 0.06 + switch kind { 5 | 9 => 1000.0, 7 => walk, 8 => 5.0, 10 => if this.key { 0.0 } else { 1000.0 }, 11 => this.dig_time(11) + 7.5, 0 => 0.0, _ => this.dig_time(kind) }); }
    // Row 0 is the grass
    let far = []; far.pad((high + 1) * 10, 999.0); let from = []; from.pad(far.len(), -1); let here = (r + 1) * 10 + c; far[here] = 0.0; let line = [here]; let i = 0;
    while i < line.len() {
        let s = line[i]; i += 1; let sc = s % 10; let sr = s / 10; let d = far[s];
        for w in 0..4 {
            let n = switch w { 0 => if sr < high { s + 10 } else { -1 }, 1 => if sc < 9 { s + 1 } else { -1 }, 2 => if sc > 0 { s - 1 } else { -1 }, _ => s - 10 };
            if n < 0 { continue; }
            let to = d + if n < 10 { cost[0] } else { cost[this.ground[n / 10 - 1][n % 10]] };
            if to < far[n] - 0.001 && to < 900.0 { far[n] = to; from[n] = s; line.push(n); }
        }
    }
    let home = 0; for k in 1..10 { if far[k] < far[home] { home = k; } }
    let to = home; let best = 0.0;
    if hot {
        let near = 999.0; for n in 0..far.len() { if far[n] < near && !this.demo_hot(n % 10, n / 10 - 1) { near = far[n]; to = n; } }
    } else if !this.chest {
        let tiles = false; for row in this.ore { if row.contains(7) { tiles = true; } }
        let g = (this.goal[1] + 1) * 10 + this.goal[0]; let shut = far[g] > 900.0; let full = this.cargo.len() >= this.room(); let top = r < 0; let some = [];
        for n in 10..far.len() {
            let ore = this.ore[n / 10 - 1][n % 10]; let worth = 0.0;
            if ore == 0 { if !shut || this.ground[n / 10 - 1][n % 10] != 8 || !this.demo_opens(n % 10, n / 10 - 1) { continue; } worth = 200.0; }
            else { worth = switch ore { 9 => if tiles { 0.0 } else { 600.0 }, 8 => 400.0, 7 => 300.0, _ => if full { 0.0 } else { [0.0, 10.0, 25.0, 60.0, 150.0][ore] } }; }
            worth /= far[n] + 1.0;
            let back = far[n] + (far[home] + abs(n / 10 - r - 1) * walk) * 1.6 + 3.0;
            if worth > best && far[n] < 900.0 && back < this.left + if top { 1.0 } else { 0.0 } { best = worth; to = n; }
        }
    }
    let way = []; while to != here && to >= 0 { way.push([to % 10, to / 10 - 1]); to = from[to]; }
    way.reverse();
    way
}
// Boulders around what it's after are blown open with the gas beside them
fn demo_opens(c, r) { for a in max(r - 1, 0)..min(r + 2, this.ground.len()) { for b in max(c - 1, 0)..min(c + 2, 10) { if this.ground[a][b] == 5 { return true; } } } false }

/* ---- What the ground does by itself ---- */

fn light(c, r, time) {
    for f in this.fuses { if f.c == c && f.r == r { return; } }
    this.fuses.push(#{ c: c, r: r, left: time });
    sound("hiss");
}

// Whether the machine is in a square, or on its way into it
fn here(c, r) { this.to == [c, r] || this.x.round().to_int() == c && this.y.round().to_int() == r }

fn move_ground(seconds) {
    this.tick += seconds;
    if this.tick >= 0.1 { this.tick = 0.0; this.flow(); }
    if this.drops.len() > 0 { this.fall(seconds); }
    if this.fuses.len() > 0 {
        let lit = this.fuses;
        this.fuses = [];
        for f in lit { f.left -= seconds; if f.left > 0.0 { this.fuses.push(f); } else { this.pop_gas(f.c, f.r); } }
    }
}

fn pop_gas(c, r) {
    if this.ground[r][c] != 8 { return; }
    this.ground[r][c] = 0;
    let p = this.seen(c, r);
    sound("boom"); shake(0.35);
    burst(p[0], p[1], "gas", 26); burst(p[0], p[1], "ember2", 14);
    for a in max(r - 1, 0)..min(r + 2, this.ground.len()) { for b in max(c - 1, 0)..min(c + 2, wide()) {
        let kind = this.ground[a][b];
        if kind == 8 { this.light(b, a, 0.25); } else if kind > 0 && kind < 7 || kind == 12 { this.ground[a][b] = 0; }
    } }
    if max(abs(this.x - c), abs(this.y - r)) < 1.6 { this.harm(8.0, "Boom!", "out"); }
}

// Loose stones shake for a moment, then fall until something stops them
fn fall(seconds) {
    let all = this.drops;
    this.drops = [];
    for d in all {
        if d.wait > 0.0 {
            // (It may have been dug up or blown away)
            if this.ground[d.r][d.c] != 6 { continue; }
            d.wait -= seconds;
            if d.wait <= 0.0 { this.ground[d.r][d.c] = 0; }
            this.drops.push(d);
            continue;
        }
        d.y += seconds * 8.0;
        let p = this.seen(d.c, d.y);
        if abs(this.x - d.c) < 0.6 && d.y > this.y - 0.75 && d.y < this.y + 0.3 { burst(p[0], p[1], "stone", 20); this.harm(6.0, "Bonk!", "thud"); continue; }
        let r = d.y.floor().to_int();
        let under = if r + 1 < this.ground.len() { this.ground[r + 1][d.c] } else { 9 };
        if under == 0 || under == 7 { this.drops.push(d); } else { this.ground[r][d.c] = 6; if abs(r - this.y) < 9.0 { sound("thud"); burst(p[0], p[1] + 0.04, "stone", 6); } }
    }
}

fn cool(c, r) {
    this.ground[r][c] = 2;
    let p = this.seen(c, r);
    burst(p[0], p[1], "foam", 12); sound("steam");
}

// Water runs down and sand slides, a square at a time, from the lowest up. Only what's near the machine moves.
fn flow() {
    let high = this.ground.len();
    let mid = this.y.to_int();
    let last = wide() - 1;
    let r = min(high - 1, mid + 10);
    let end = max(0, mid - 10);
    while r >= end {
        let c = 0;
        while c <= last {
            let kind = this.ground[r][c];
            if kind < 6 || kind > 12 { c += 1; continue; }
            let under = if r + 1 < high { this.ground[r + 1][c] } else { 9 };
            if kind == 6 {
                if under == 0 || under == 7 {
                    let fresh = true;
                    for d in this.drops { if d.c == c && d.r == r && d.wait > 0.0 { fresh = false; } }
                    if fresh { this.drops.push(#{ c: c, r: r, y: r * 1.0, wait: 0.8 }); sound("creak"); }
                }
            } else if kind == 12 {
                if (under == 0 || under == 7) && !this.here(c, r + 1) { this.ground[r][c] = under; this.ground[r + 1][c] = 12; }
                else if r + 1 < high {
                    for n in [c - 1, c + 1] {
                        if n < 0 || n > last || this.ground[r][n] != 0 || this.ground[r + 1][n] != 0 || this.here(n, r) || this.here(n, r + 1) { continue; }
                        this.ground[r][c] = 0; this.ground[r + 1][n] = 12;
                        break;
                    }
                }
            } else if kind == 7 {
                if under == 0 { this.ground[r][c] = 0; this.ground[r + 1][c] = 7; }
                else if under == 11 { this.ground[r][c] = 0; this.cool(c, r + 1); }
                else {
                    let to = 0;
                    let near = 99;
                    for way in [-1, 1] {
                        let n = c + way;
                        if n < 0 || n > last { continue; }
                        if this.ground[r][n] == 11 { this.ground[r][c] = 0; this.cool(n, r); near = 99; break; }
                        // It runs along to the nearest place to fall, or out from under the water over it
                        let far = 1;
                        while n >= 0 && n <= last && this.ground[r][n] == 0 {
                            if r + 1 < high && (this.ground[r + 1][n] == 0 || this.ground[r + 1][n] == 11) { if far < near { near = far; to = way; } break; }
                            n += way; far += 1;
                        }
                        if near == 99 && r > 0 && this.ground[r - 1][c] == 7 && this.ground[r][c + way] == 0 { near = 98; to = way; }
                    }
                    if near == 98 {
                        let top = r - 1;
                        while top > 0 && this.ground[top - 1][c] == 7 { top -= 1; }
                        this.ground[top][c] = 0; this.ground[r][c + to] = 7;
                        if to > 0 { c += 1; }
                    } else if near < 98 {
                        this.ground[r][c] = 0; this.ground[r][c + to] = 7;
                        // (So it isn't moved twice)
                        if to > 0 { c += 1; }
                    }
                }
            }
            c += 1;
        }
        r -= 1;
    }
}

fn reach() {
    let c = this.x.to_int();
    let r = this.y.to_int();
    let p = this.seen(this.x, this.y);
    if r < 0 {
        // Home: everything is sold, and the battery charges
        if this.cargo.len() > 0 {
            let sum = 0;
            for n in this.cargo { sum += worth(n); }
            this.coins += sum; this.cargo = []; this.trips += 1;
            sound("sell"); rise("+" + sum, p[0], p[1] - 0.1, 0.08, "gold"); burst(p[0], p[1], "gold", 24);
        }
        let i = this.site - 1;
        for t in this.bag { this.tiles[i] |= 1 << t; this.marks[t] = (); sound("chest"); rise("Tile " + bits(this.tiles[i]) + " of 2", limit(p[0], 0.2, 0.8), p[1] - 0.18, 0.06, "light"); }
        this.bag = [];
        if i < 8 && this.stars[i] > 0 { this.stars[i] = 1 + bits(this.tiles[i]); }
        if this.chest {
            this.phase = "won"; this.wait = 0.8; this.stick_up(); this.chest = false; this.coins += this.prize();
            this.reached = max(this.reached, this.site + 1);
            this.fresh = i < 8 && this.stars[i] == 0;
            if i < 8 { this.stars[i] = 1 + bits(this.tiles[i]); this.won = this.stars[i]; }
            if this.fresh { this.tell("found" + this.site); }
            sound("win");
            fireworks(["g1", "g2", "g3", "g4"], 0.5);
        }
        return;
    }
    let n = this.ore[r][c];
    if n == 0 { return; }
    if n == 9 { this.chest = true; this.ore[r][c] = 0; sound("chest"); rise(if this.is_piece() { "A piece!" } else { "Treasure!" }, limit(p[0], 0.2, 0.8), p[1] - 0.08, 0.08, "gold"); burst(p[0], p[1], "gold", 30); return; }
    if n == 8 { this.key = true; this.ore[r][c] = 0; sound("open"); rise("A key!", limit(p[0], 0.2, 0.8), p[1] - 0.08, 0.075, "gold"); burst(p[0], p[1], "gold", 20); return; }
    if n == 7 { this.bag.push(if this.marks[0] == [c, r] { 0 } else { 1 }); this.ore[r][c] = 0; sound("chest"); rise("A painted tile!", limit(p[0], 0.3, 0.7), p[1] - 0.08, 0.065, "light"); burst(p[0], p[1], "tile", 20); return; }
    if this.cargo.len() >= this.room() { sound("full"); rise("Hold is full", limit(p[0], 0.2, 0.8), p[1] - 0.08, 0.055, "light"); return; }
    this.cargo.push(n);
    this.ore[r][c] = 0;
    sound("gem"); burst(p[0], p[1], "g" + n, 10); rise("+" + worth(n), p[0], p[1] - 0.08, 0.05, "g" + n);
}

fn bits(n) { (n & 1) + (n >> 1 & 1) }
// Whether what's at the bottom is a piece, or a chest once that's home
fn is_piece() { this.site <= 8 && this.stars[this.site - 1] == 0 }

fn tow() {
    sound("out"); shake(0.4);
    rise("Battery empty!", 0.5, 0.55, 0.08, "light");
    if this.chest { this.chest = false; this.ore[this.goal[1]][this.goal[0]] = 9; }
    for t in this.bag { let m = this.marks[t]; this.ore[m[1]][m[0]] = 7; }
    this.bag = [];
    this.cargo = []; this.x = 4.0; this.y = -1.0; this.to = (); this.dug = 0.0; this.left = 1.0; this.stick_up(); this.trips += 1;
}

fn finished() { false }
fn status() { if this.phase == "map" { return "Map of sites"; } "Site " + this.site + ", " + this.name + ". " + counted(this.coins, "coin") + ", " + this.cargo.len() + " of " + this.room() + " gems in the hold, battery " + (this.left / this.charge() * 100.0).round().to_int() + " percent" }

/* ---- Drawing. The view is 10 squares across, and follows the machine down ---- */

fn one() { 0.1 }
fn from() { limit(this.shown, 1.2, max(this.ground.len() - 7.0, 1.2)) }
fn seen(x, y) { [(x + 0.5) * one(), 0.72 + (y - this.from()) * one()] }

// Draws stretches `more` squares larger all round than they are, with round ends. The first column is off the left side.
fn lay(list, from, more, lower, color) { let u = one(); draw_stretches(list, 0.0 - u, from + lower * u, u, more, 0.4, color); }

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    if this.phase == "won" && this.site <= 8 { this.draw_fair(); return; }
    let u = one();
    let top = 0.72 - (this.from() + 0.5) * u;
    let high = this.ground.len();
    if top > -0.1 { this.draw_top(top); }
    // Full screen shows more all round, so the ground goes on there in plain bands, darker as nobody can dig it
    for k in 1..5 { let y = max(top + ((k - 1) * high / 4) * u, -1.0); let end = if k == 4 { 3.0 } else { top + (k * high / 4) * u }; if end > y { plain_rect(-1.2, y, 3.4, end - y, "dirt" + k); } }
    let from = max(top, -1.0);
    // (Stones and darker patches out there too, which go by with the ground)
    if from < 1.7 { for i in 0..64 { let deep = (i / 2 * 0.137 + luck(i + 60) * 0.08 + top + 40.0) % 2.2 - 0.3; if deep < top + 0.03 { continue; } let x = if i % 2 == 0 { -0.04 - luck(i) * 1.0 } else { 1.04 + luck(i) * 1.0 }; let s = 0.03 + luck(i + 30) * 0.07; if i % 4 < 2 { plain_oval(x - s, deep, s * 2.0, s * 1.1, fade("edge", 0.5)); } else { oval(x - s * 0.3, deep, s * 0.6, s * 0.45, mix("dirt2", "edge", 0.3)); } } }
    for x in [-1.2, 1.0] { plain_rect(x, from, 1.2, 3.0 - from, fade("edge", 0.3)); }
    if top < -0.05 { plain_rect(0.0, from, 1.0, -0.05 - from, fade("edge", 0.3)); }
    plain_rect(0.0, 1.6, 1.0, 1.4, fade("edge", 0.3));
    let first = max(((-top / u).floor()).to_int() - 1, 0);
    let last = min(first + 18, high);
    // The ground, in layers that run into each other: each harder kind lies over the one before, with light on its upper edge
    let kinds = [];
    let holes = [];
    let sands = [];
    let pools = [];
    for r in first..last {
        let deep = limit(r * 4 / high + 1, 1, 4);
        let line = [deep];
        let open = [0];
        let sand = [0];
        let pool = [0];
        let kind = 0;
        for k in this.ground[r] {
            if k > 0 && k < 5 { kind = k; } else { kind = deep; }
            line.push(kind);
            open.push(if k == 0 || k == 11 { 1 } else { 0 });
            pool.push(if k == 7 { 1 } else { 0 });
            sand.push(if k == 12 { 1 } else { 0 });
        }
        line.push(deep);
        open.push(0);
        sand.push(0);
        pool.push(0);
        kinds.push(line);
        holes.push(open);
        sands.push(sand);
        pools.push(pool);
    }
    let down = top + first * u;
    if kinds.len() > 0 {
        lay([[1, 0, wide(), kinds.len()]], down, 0.0, 0.0, "dirt1");
        for k in 2..5 {
            let list = stretches(kinds, k, 99);
            lay(list, down, 0.05, -0.05, mix("dirt" + k, "light", 0.16));
            lay(list, down, 0.05, 0.03, "dirt" + k);
        }
        for r in 0..kinds.len() {
            let at = r + first;
            let y = down + r * u;
            for c in 0..wide() + 2 {
                let n = (at * 5 + c * 3 + (at * c) % 4) % 9;
                if n > 6 || n == 2 || holes[r][c] == 1 { continue; }
                let fill = "dirt" + kinds[r][c];
                let x = (c - 1) * u;
                if n < 4 { let s = 0.018 + n * 0.006; plain_oval(x + 0.015 + n * 0.013, y + 0.02 + (n * 7 % 5) * 0.012, s * 1.5, s, mix(fill, "edge", 0.22)); }
                else if n == 4 { oval(x + 0.03, y + 0.04, 0.034, 0.026, mix(fill, "light", 0.12)); }
                else { plain_oval(x + 0.045, y + 0.055, 0.03, 0.02, mix(fill, "light", 0.18)); }
            }
        }
        let sandy = stretches(sands, 1, 99);
        lay(sandy, down, 0.05, -0.05, mix("sand", "light", 0.4));
        lay(sandy, down, 0.05, 0.03, "sand");
        // What's been dug out, with a dark edge and round ends
        let dug = stretches(holes, 1, 99);
        lay(dug, down, 0.1, 0.0, "edge");
        lay(dug, down, 0.0, 0.05, mix("cave", "edge", 0.45));
        lay(dug, down, -0.03, 0.17, "cave");
        // Stones in the wall at the back
        for r in 0..kinds.len() { for c in 1..wide() + 1 { let n = ((r + first) * 7 + c * 5) % 6; if holes[r][c] == 1 && n < 2 { plain_oval((c - 1) * u + 0.02 + n * 0.02, down + r * u + 0.045, 0.036, 0.026, mix("cave", "light", 0.1)); } } }
        let deeps = stretches(pools, 1, 99);
        lay(deeps, down, 0.05, 0.02, mix("water", "edge", 0.45));
        lay(deeps, down, 0.0, 0.02, mix("water", "light", 0.18));
        // (Darker away from its edges, as the cave is)
        lay(deeps, down, -0.03, 0.13, mix("water", "edge", 0.12));
    }
    if top > -0.1 { let green = this.pale("grass"); let green2 = this.pale("grass2"); plain_rect(-1.2, top - 0.012, 3.4, 0.03, green); for i in -14..42 { plain_oval(i * 0.042 - 0.04, top - 0.008, 0.05, 0.045 + (i % 3) * 0.008, green); } for i in -18..50 { let x = i * 0.033; line(x, top - 0.008, x + sin(this.time * 1.5 + i * 0.7) * 0.008, top - 0.034 - (i % 4) * 0.005, 0.006, if i % 2 == 0 { green } else { green2 }); } line(-1.2, top - 0.012, 2.2, top - 0.012, 0.008, green2); for c in 0..wide() { if this.ground[0][c] == 0 { plain_rect(c * u - 0.01, top - 0.022, u + 0.02, 0.08, "edge"); plain_rect(c * u, top - 0.022, u, 0.1, "cave"); } } }
    for r in first..last {
        for c in 0..wide() {
            let x = c * u;
            let y = top + r * u;
            let k = this.ground[r][c];
            if k > 5 { this.draw_square(k, x, y, c, r); }
            if k == 5 { oval(x + 0.004, y + 0.006, u - 0.008, u - 0.012, "boulder"); plain_oval(x + 0.014, y + 0.05, u * 0.7, u * 0.36, mix("boulder", "edge", 0.22)); plain_oval(x + 0.012, y + 0.014, u * 0.7, u * 0.62, "boulder"); plain_oval(x + 0.022, y + 0.02, u * 0.3, u * 0.2, mix("boulder", "light", 0.4)); for b in [[0.056, 0.03, 0.014], [0.036, 0.056, 0.011], [0.066, 0.058, 0.009]] { plain_oval(x + b[0], y + b[1], b[2], b[2] * 0.8, mix("boulder", "edge", 0.3)); } continue; }
            let n = this.ore[r][c];
            if n == 9 { this.draw_goal(x + 0.05, y + 0.052, 0.094); }
            else if n == 8 { draw_key(x + 0.05, y + 0.05 + wave(2.0, 0.0) * 0.004, 0.08); }
            else if n == 7 { draw_tile(x + 0.05, y + 0.05, 0.07, this.marks[0] == [c, r]); }
            else if n > 0 { let s = 0.062 + n * 0.004; glow(x + 0.02, y + 0.02, 0.06, 0.06, 0.03, fade("g" + n, 0.35)); if n == 1 { sign("drop", x + 0.05 - s / 2, y + 0.05 - s / 2, s, s, "g1"); } else if n == 2 { rect(x + 0.05 - s / 2, y + 0.05 - s * 0.33, s, s * 0.66, 0.012, "g2"); plain_rect(x + 0.05 - s * 0.36, y + 0.05 - s * 0.24, s * 0.72, s * 0.2, 0.004, mix("g2", "light", 0.5)); } else { sign(if n == 3 { "diamond" } else { "gem" }, x + 0.05 - s / 2, y + 0.05 - s / 2, s, s, "g" + n); // (The flat face on top, and the light on its left)
                    if n == 3 { plain_sign("diamond", x + 0.05 - s * 0.26, y + 0.05 - s * 0.3, s * 0.52, s * 0.52, mix("g3", "light", 0.32)); } else { plain_rect(x + 0.05 - s * 0.24, y + 0.05 - s * 0.36, s * 0.48, s * 0.16, 0.003, mix("g4", "light", 0.55)); triangle(x + 0.05 - s * 0.2, y + 0.05 + s * 0.36, s * 0.4, -s * 0.5, mix("g4", "light", 0.3)); } } let shine = wave(1.1, r * 1.7 + c * 2.9); if n > 1 && shine > 0.8 { let g = (shine - 0.8) * 0.17; sign("star", x + 0.068 - g / 2, y + 0.034 - g / 2, g, g, "light"); } }
        }
    }
    if high < first + 18 { plain_rect(-1.2, top + high * u, 3.4, 2.0, "edge"); }
    for d in this.drops { if d.wait <= 0.0 { let p = this.seen(d.c, d.y); draw_loose(p[0], p[1]); } }
    let p = this.seen(this.x, this.y);
    if this.dark && this.y > 0.5 { this.draw_dark(p[0], p[1], top, first, last); }
    this.machine(p[0], p[1]);
    for f in this.fuses { let q = this.seen(f.c, f.r); let big = 0.07 + (f.left * 9.0 % 1.0) * 0.05; ring(q[0] - big, q[1] - big, big * 2, big * 2, 0.01, "warn"); }
    this.over();
}

// The King took the color from the land up here, and some comes back with every piece
fn pale(color) { let lost = 0.6 * (8 - this.pieces()) / 8; if lost <= 0.0 { color } else { mix(color, "gray", lost) } }

fn draw_top(top) {
    plain_rect(-2.0, -1.0, 5.0, max(top + 1.0, 0.0), this.pale("sky"));
    glow(0.72, top - 0.62, 0.16, 0.16, 0.1, this.pale("sun"));
    oval(0.74, top - 0.6, 0.12, 0.12, this.pale("sun"));
    for i in 0..3 { let x = ((i * 0.43 + this.time * 0.006) % 1.4) - 0.25; let y = top - 0.62 + (i * 0.11) % 0.2; sign("cloud", x, y, 0.24, 0.12, fade("cloud", 0.85)); }
    let hills = [this.pale("hill"), this.pale(mix("hill", "grass", 0.4))];
    for i in -4..10 { plain_oval(i * 0.27 - 0.2, top - 0.17 - (i % 2) * 0.05, 0.46, 0.5, hills[abs(i % 2)]); }
    // The barn where gems are sold
    rect(0.05, top - 0.2, 0.25, 0.2, 0.012, this.pale("barn"));
    triangle(0.02, top - 0.3, 0.31, 0.12, this.pale("roof"));
    rect(0.125, top - 0.13, 0.1, 0.13, 0.01, this.pale("roof"));
    sign("gem", 0.148, top - 0.115, 0.055, 0.05, "g4");
    rect(0.87, top - 0.12, 0.012, 0.12, 0.004, this.pale("roof")); rect(0.8, top - 0.19, 0.16, 0.085, 0.015, "panel"); text("Site " + this.site, 0.88, top - 0.146, 0.04, "ink");
    // Digby waits beside the hole, and Granny Marl once she's met
    this.stand("digby", 0.6, top + 0.004, 0.1);
    if this.pieces() > 2 { this.stand("marl", 0.71, top + 0.004, 0.09); }
}

// Somebody standing with their foot at y
fn stand(who, x, y, s) {
    let glad = this.chest || this.phase != "dig";
    goo(#{ name: "stands " + who, x: x - s / 2, y: y - s, size: s, color: who, mood: if this.hurt > 0.0 { "surprised" } else if glad { "joy" } else { "happy" } });
    if who == "digby" { rect(x - s * 0.36, y - s * 1.02, s * 0.72, s * 0.22, s * 0.1, "gold"); rect(x - s * 0.46, y - s * 0.86, s * 0.92, s * 0.08, s * 0.04, "body2"); }
    else { sign("cloud", x - s * 0.42, y - s * 1.2, s * 0.84, s * 0.42, "light"); }
}

fn draw_loose(x, y) {
    rect(x - 0.045, y - 0.043, 0.09, 0.088, 0.03, "stone");
    line(x - 0.012, y - 0.04, x + 0.008, y - 0.012, 0.007, "crack");
    line(x + 0.008, y - 0.012, x - 0.01, y + 0.012, 0.007, "crack");
    line(x - 0.01, y + 0.012, x + 0.006, y + 0.036, 0.007, "crack");
    line(x + 0.008, y - 0.012, x + 0.034, y - 0.004, 0.006, "crack");
}

fn draw_key(x, y, s) {
    ring(x - s * 0.22, y - s * 0.5, s * 0.44, s * 0.44, s * 0.13, "gold");
    rect(x - s * 0.065, y - s * 0.08, s * 0.13, s * 0.58, s * 0.03, "gold");
    rect(x, y + s * 0.3, s * 0.24, s * 0.1, s * 0.02, "gold"); rect(x, y + s * 0.14, s * 0.19, s * 0.09, s * 0.02, "gold");
}

fn draw_tile(x, y, s, first) {
    rect(x - s / 2, y - s / 2, s, s, s * 0.14, "tile");
    plain_sign(if first { "flower" } else { "heart" }, x - s * 0.32, y - s * 0.32, s * 0.64, s * 0.64, if first { "tile1" } else { "tile2" });
}

fn draw_goal(x, y, s) { if this.is_piece() { piece(this.site, x, y, s); } else { this.draw_chest(x, y, s); } }

// A square that isn't plain ground
fn draw_square(kind, x, y, c, r) {
    switch kind {
        6 => { let shiver = 0.0; for d in this.drops { if d.wait > 0.0 && d.c == c && d.r == r { shiver = sin(this.time * 50.0) * 0.004; } } draw_loose(x + 0.05 + shiver, y + 0.05); }
        7 => {
            let top = if r > 0 && this.ground[r - 1][c] == 7 { 0.0 } else { 0.01 };
            if top > 0.0 { for i in 0..2 { let h = wave(2.2, c * 1.3 + i * 0.65) * 0.004; plain_rect(x + 0.006 + i * 0.046, y + top + h, 0.044, 0.01, 0.005, "foam"); } }
            else if (c + r) % 3 == 0 { plain_oval(x + 0.04, y + 0.05 + wave(1.4, c + r * 2.0) * 0.02, 0.014, 0.014, fade("foam", 0.6)); }
        }
        8 => {
            let big = 1.0 + wave(1.6, c * 1.7 + r) * 0.06;
            for f in this.fuses { if f.c == c && f.r == r { big = 1.15 + sin(this.time * 40.0) * 0.1; } }
            oval(x + 0.05 - 0.046 * big, y + 0.05 - 0.046 * big, 0.092 * big, 0.092 * big, "gas");
            sign("cloud", x + 0.018, y + 0.028, 0.064, 0.044, "gas2");
        }
        9 => {
            plain_rect(x, y, 0.1, 0.1, "mortar");
            for i in 0..2 { let off = if (r * 2 + i) % 2 == 0 { 0.0 } else { 0.05 }; rect(x + 0.003, y + 0.003 + i * 0.05, if off > 0.0 { 0.044 } else { 0.094 }, 0.044, 0.008, "brick"); if off > 0.0 { rect(x + 0.053, y + 0.003 + i * 0.05, 0.044, 0.044, 0.008, "brick"); } }
        }
        10 => {
            plain_rect(x, y, 0.1, 0.1, "mortar");
            rect(x + 0.01, y + 0.005, 0.08, 0.09, 0.02, "door");
            for i in 1..3 { line(x + 0.01 + i * 0.027, y + 0.012, x + 0.01 + i * 0.027, y + 0.088, 0.004, "crack"); }
            oval(x + 0.032, y + 0.03, 0.036, 0.04, "gold"); plain_oval(x + 0.043, y + 0.038, 0.014, 0.014, "crack"); plain_rect(x + 0.047, y + 0.046, 0.006, 0.016, "crack");
        }
        11 => {
            let heat = 0.5 + wave(1.5, c * 1.9 + r * 0.8) * 0.5;
            glow(x - 0.01, y - 0.01, 0.12, 0.12, 0.04, fade("ember", 0.5));
            rect(x + 0.004, y + 0.006, 0.092, 0.09, 0.022, mix("ember", "red", 0.4 - heat * 0.4));
            sign("drop", x + 0.018, y + 0.022, 0.032, 0.05, "ember2"); sign("drop", x + 0.052, y + 0.036 - heat * 0.008, 0.026, 0.042, "ember2");
        }
        12 => for i in 0..2 { let off = ((c * 7 + r * 5 + i * 3) % 4) * 0.012; plain_rect(x + 0.012 + off, y + 0.025 + i * 0.045, 0.04, 0.007, 0.0035, mix("sand", "dirt1", 0.35)); },
        _ => {}
    }
}

// Only what's near can be seen in the dark, and things worth finding glint
fn draw_dark(x, y, top, first, last) {
    let much = limit(this.y / 6.0, 0.0, 1.0);
    for i in 0..10 { let near = 0.17 + i * 0.016; ring(x - 2.2, y - 2.2, 4.4, 4.4, 2.2 - near, fade("dark", much * if i == 9 { 0.75 } else { 0.17 })); }
    for r in first..last { for c in 0..wide() {
        let n = this.ore[r][c];
        if n == 0 { continue; }
        let shine = wave(0.9, r * 1.7 + c * 2.9);
        let px = c * 0.1 + 0.05;
        let py = top + r * 0.1 + 0.05;
        if distance(px, py, x, y) < 0.25 { continue; }
        let s = if n > 6 { 0.05 + shine * 0.012 } else { 0.014 + max(shine, 0.0) * 0.022 };
        plain_sign("star", px - s / 2, py - s / 2, s, s, if n > 6 { "gold" } else { "g" + n });
    } }
}

/* ---- The Goo-Go-Round. Each piece is drawn around x, y, `s` across ---- */

fn piece(n, x, y, s) {
    switch n {
        1 => {
            rect(x - s * 0.5, y - s * 0.02, s, s * 0.2, s * 0.09, "wood2");
            oval(x - s * 0.5, y - s * 0.17, s, s * 0.28, "wood");
            for i in 0..3 { let w = [0.3, 0.46, 0.3][i]; line(x - s * w * 0.8, y - s * (0.1 - i * 0.07), x + s * w * 0.8, y - s * (0.1 - i * 0.07), s * 0.015, "wood2"); } for i in 0..7 { plain_oval(x - s * 0.43 + i * s * 0.13, y + s * (0.075 + [0.0, 0.025, 0.04, 0.045, 0.04, 0.025, 0.0][i] - 0.02), s * 0.07, s * 0.07, ["red", "gold", "hero"][i % 3]); }
        }
        2 => {
            rect(x - s * 0.08, y - s * 0.5, s * 0.16, s, s * 0.06, "cream");
            for i in 0..5 { let h = y - s * 0.38 + i * s * 0.18; line(x - s * 0.055, h + s * 0.06, x + s * 0.055, h, s * 0.055, "red"); }
        }
        3 => {
            for i in 0..4 { rect(x - s * 0.5, y - s * 0.09, s, s * 0.18, s * 0.04, "cog", i * 45); }
            oval(x - s * 0.38, y - s * 0.38, s * 0.76, s * 0.76, "cog");
            oval(x - s * 0.17, y - s * 0.17, s * 0.34, s * 0.34, "gold"); plain_oval(x - s * 0.07, y - s * 0.07, s * 0.14, s * 0.14, "crack");
        }
        4 => {
            tube([[x + s * 0.42, y + s * 0.2], [x - s * 0.1, y + s * 0.2], [x - s * 0.1, y - s * 0.12], [x + s * 0.12, y - s * 0.12]], s * 0.12, "brass");
            rect(x - s * 0.42, y + s * 0.12, s * 0.34, s * 0.16, s * 0.04, "brass2");
            triangle(x - s * 0.02, y - s * 0.4, s * 0.52, s * 0.5, "brass");
            oval(x - s * 0.04, y + s * 0.0, s * 0.56, s * 0.15, "brass2");
        }
        5 => {
            rect(x - s * 0.46, y + s * 0.2, s * 0.92, s * 0.17, s * 0.08, "snail");
            rect(x + s * 0.27, y - s * 0.2, s * 0.17, s * 0.5, s * 0.08, "snail");
            oval(x - s * 0.4, y - s * 0.26, s * 0.62, s * 0.56, "shell");
            ring(x - s * 0.29, y - s * 0.15, s * 0.4, s * 0.35, s * 0.05, "brass2"); plain_oval(x - s * 0.15, y - s * 0.03, s * 0.12, s * 0.12, "brass2");
            rect(x - s * 0.28, y - s * 0.34, s * 0.38, s * 0.13, s * 0.06, "red");
            line(x + s * 0.31, y - s * 0.2, x + s * 0.28, y - s * 0.36, s * 0.035, "snail"); line(x + s * 0.4, y - s * 0.2, x + s * 0.43, y - s * 0.36, s * 0.035, "snail");
            plain_oval(x + s * 0.34, y - s * 0.12, s * 0.07, s * 0.09, "crack");
        }
        6 => {
            triangle(x - s * 0.5, y - s * 0.3, s, s * 0.46, "red");
            triangle(x - s * 0.24, y - s * 0.3, s * 0.48, s * 0.46, "cream"); triangle(x - s * 0.09, y - s * 0.3, s * 0.18, s * 0.46, "red");
            for i in 0..6 { oval(x - s * 0.5 + i * s * 0.167, y + s * 0.09, s * 0.167, s * 0.16, if i % 2 == 0 { "gold" } else { "hero" }); }
        }
        7 => { glow(x - s * 0.5, y - s * 0.5, s, s, s * 0.4, fade("gold", 0.5)); sign("star", x - s * 0.45, y - s * 0.46, s * 0.9, s * 0.9, "gold"); }
        _ => { sign("moon", x - s * 0.42, y - s * 0.42, s * 0.84, s * 0.84, "moon", -40); rect(x - s * 0.2, y + s * 0.06, s * 0.36, s * 0.11, s * 0.05, "cream"); }
    }
}

// What's been found of it, with its floor at y, `s` across. It turns once it's whole. Nothing shows what's missing, since nobody
// knows what it is until the end.
fn go_round(x, y, s, riders) {
    let has = [];
    for n in this.stars { has.push(n > 0); }
    if !has[0] { text("?", x, y - s * 0.32, s * 0.5, "light"); return; }
    let whole = this.pieces() == 8;
    let turn = if whole { this.time * 0.9 } else { 0.9 };
    let fresh = if this.phase == "won" && this.fresh { this.site } else { 0 };
    // The seats go around the pole
    piece(1, x, y, s * 0.96 * this.popped(1, fresh));
    if has[2] { piece(3, x, y + s * 0.11, s * 0.24 * this.popped(3, fresh)); }
    for front in [false, true] {
        if front && has[1] { piece(2, x, y - s * 0.36, s * 0.68 * this.popped(2, fresh)); }
        for i in 0..2 {
            let a = turn + i * 3.14159;
            if (cos(a) > 0.0) != front { continue; }
            let px = x + sin(a) * s * 0.32;
            let py = y - s * 0.24 + cos(a) * s * 0.035 + if whole { sin(turn * 2.0 + i * 1.6) * s * 0.025 } else { 0.0 };
            if !has[[4, 7][i]] { continue; }
            if has[5] { line(px, y - s * 0.6, px, py + s * 0.08, s * 0.018, "brass"); }
            if riders && i == 0 { goo(#{ name: "rider", x: px - s * 0.13, y: py - s * 0.27, size: s * 0.23, color: "hero", mood: "joy" }); }
            piece([5, 8][i], px, py, s * 0.26 * this.popped([5, 8][i], fresh));
        }
    }
    if has[3] { piece(4, x - s * 0.38, y - s * 0.13, s * 0.2 * this.popped(4, fresh)); }
    if has[5] { piece(6, x, y - s * 0.72, s * 1.04 * this.popped(6, fresh)); }
    if has[6] { piece(7, x, y - s * 1.07, s * 0.2 * this.popped(7, fresh)); }
}
fn popped(n, fresh) { if n == fresh { grow("piece" + n) } else { 1.0 } }

// Where the pieces are put together, when one comes home
fn draw_fair() {
    plain_rect(-2.0, -1.0, 5.0, 3.0, this.pale("fair"));
    glow(0.04, 0.04, 0.2, 0.2, 0.12, this.pale("sun")); oval(0.07, 0.07, 0.14, 0.14, this.pale("sun"));
    for i in 0..3 { let x = ((i * 0.43 + this.time * 0.006) % 1.4) - 0.25; sign("cloud", x, 0.08 + (i * 0.11) % 0.2, 0.24, 0.12, fade("cloud", 0.85)); }
    for i in 0..7 { plain_oval(i * 0.36 - 0.9, 0.62 - (i % 2) * 0.06, 0.62, 0.7, this.pale(if i % 2 == 0 { "hill" } else { mix("hill", "grass", 0.4) })); }
    plain_rect(-2.0, 0.85, 5.0, 2.0, this.pale("grass"));
    plain_oval(0.08, 0.8, 0.84, 0.17, this.pale(mix("grass", "edge", 0.2)));
    this.go_round(0.5, 0.82, 0.62, this.pieces() == 8);
    this.stand("digby", 0.12, 0.93, 0.15);
    if this.pieces() > 2 { this.stand("marl", 0.88, 0.93, 0.14); }
    if this.talking() { this.draw_talk(); return; }
    if this.wait > 0.0 { return; }
    rect(0.05, 1.0, 0.9, 0.52, 0.06, "shade");
    rect(0.07, 1.02, 0.86, 0.48, 0.05, "panel");
    text(if this.fresh { "Piece " + this.pieces() + " of 8 is home!" } else if demo() { "The treasure is found!" } else { "You found the treasure!" }, 0.5, 1.08, 0.058, "button");
    for i in 0..3 { let big = if i == 1 { 0.12 } else { 0.1 }; sign("star", 0.5 + (i - 1) * 0.13 - big / 2, 1.185 - big / 2, big, big, if i < this.won { "gold" } else { "closed" }); }
    text(if this.won < 3 { "+" + counted(this.prize(), "coin") + ". Tiles: " + (this.won - 1) + " of 2" } else { "+" + counted(this.prize(), "coin") + ", and both tiles" }, 0.5, 1.295, 0.044, "ink");
    rect(0.36, 1.36, 0.55, 0.13, 0.05, "button");
    text("Site " + (this.site + 1), 0.635, 1.425, 0.056, "light");
    rect(0.09, 1.36, 0.23, 0.13, 0.05, "good");
    text("Map", 0.205, 1.425, 0.05, "light");
}

// The sites lie on a path that goes down through the ground, under the Goo-Go-Round
fn draw_map() {
    plain_rect(-2.0, -1.0, 5.0, 2.0, this.pale("fair"));
    for i in 0..7 { plain_oval(i * 0.36 - 0.9, 0.36 - (i % 2) * 0.05, 0.62, 0.5, this.pale(if i % 2 == 0 { "hill" } else { mix("hill", "grass", 0.4) })); }
    plain_rect(-2.0, 0.48, 5.0, 3.0, "dirt1");
    for i in 0..3 { for k in 0..11 { plain_oval(-0.95 + k * 0.29, 0.7 + i * 0.2 + (k % 2) * 0.015, 0.36, 0.1, "dirt" + (i + 2)); } plain_rect(-1.0, 0.74 + i * 0.2, 3.0, 3.0, "dirt" + (i + 2)); }
    plain_rect(-2.0, 0.47, 5.0, 0.035, this.pale("grass"));
    line(-1.0, 0.472, 2.0, 0.472, 0.01, this.pale("grass2"));
    this.go_round(0.5, 0.42, 0.33, false);
    let map = this.map();
    draw_map_stars(map, 0.03, 0.03);
    rect(0.72, 0.03, 0.25, 0.085, 0.042, "shade"); piece(1, 0.768, 0.073, 0.07); text_left(this.pieces() + "/8", 0.815, 0.074, 0.044, "light");
    draw_map_path(map);
    rect(0.16, 1.285, 0.68, 0.075, 0.037, "shade");
    text("You're at " + this.name, 0.5, 1.323, 0.042, "light");
}

fn draw_chest(x, y, s) { rect(x - s / 2, y - s * 0.12, s, s * 0.52, s * 0.08, "chest"); rect(x - s / 2, y - s * 0.42, s, s * 0.36, s * 0.16, "chest"); rect(x - s / 2, y - s * 0.13, s, s * 0.1, 0.003, "gold"); rect(x - s * 0.09, y - s * 0.17, s * 0.18, s * 0.22, 0.006, "gold"); }

fn machine(x, y) {
    let shiver = if this.digging { sin(this.time * 70.0) * 0.0025 } else { 0.0 };
    x += shiver;
    let side = if this.way[0] < 0 { -1.0 } else { 1.0 };
    // The drill, out in front of it
    let fx = this.way[0] * 1.0;
    let fy = this.way[1] * 1.0;
    let turn = if fy > 0.0 { 180 } else if fy < 0.0 { 0 } else { 90 * side.to_int() };
    let cx = x + fx * 0.052;
    let cy = y + fy * 0.05 + (if fy == 0.0 { 0.004 } else { 0.0 });
    for k in 0..4 {
        let w = 0.056 - k * 0.013;
        let slide = if this.digging { (this.time * 9.0) % 1.0 * 0.004 } else { 0.0 };
        let ox = cx + fx * (k * 0.011 + slide);
        let oy = cy + fy * (k * 0.011 + slide);
        rect(ox - (if fx == 0.0 { w / 2 } else { 0.008 }), oy - (if fx == 0.0 { 0.008 } else { w / 2 }), if fx == 0.0 { w } else { 0.016 }, if fx == 0.0 { 0.016 } else { w }, 0.005, if k % 2 == 0 { "drill" } else { "drill2" });
    }
    // Treads, body, and the goo under its glass
    rect(x - 0.045, y + 0.022, 0.09, 0.03, 0.015, "tread");
    for k in 0..3 { oval(x - 0.036 + k * 0.027, y + 0.028, 0.018, 0.018, "wheel"); }
    rect(x - 0.043, y - 0.012, 0.086, 0.04, 0.012, "body");
    rect(x - 0.043, y + 0.012, 0.086, 0.01, 0.003, "body2");
    goo(#{ name: "hero", x: x - 0.031, y: y - 0.056, size: 0.06, color: "hero", mood: if this.hurt > 0.0 { "dizzy" } else if this.left < 6.0 { "worried" } else { "happy" } });
    oval(x - 0.038, y - 0.06, 0.076, 0.07, "glass");
    if this.chest { this.draw_goal(x, y - 0.082, 0.056); }
}

fn icon(id, x, y, s) {
    switch id {
        "drill" => { for k in 0..4 { let w = s * (0.8 - k * 0.2); rect(x - w / 2, y - s * 0.36 + k * s * 0.19, w, s * 0.17, s * 0.05, if k % 2 == 0 { "drill" } else { "drill2" }); } }
        "hold" => { rect(x - s * 0.42, y - s * 0.12, s * 0.84, s * 0.48, s * 0.08, "chest"); sign("gem", x - s * 0.3, y - s * 0.42, s * 0.34, s * 0.32, "g4"); sign("diamond", x - s * 0.02, y - s * 0.42, s * 0.32, s * 0.32, "g3"); }
        "engine" => sign("bolt", x - s * 0.32, y - s * 0.42, s * 0.64, s * 0.84, "gold"),
        _ => { rect(x - s * 0.26, y - s * 0.32, s * 0.52, s * 0.72, s * 0.1, "good"); rect(x - s * 0.12, y - s * 0.43, s * 0.24, s * 0.13, s * 0.03, "drill2"); }
    }
}

fn over() {
    coin_badge("" + this.coins, 0.03, 0.03, 0.27);
    // The battery, and the hold
    let part = limit(this.left / this.charge(), 0.0, 1.0);
    rect(0.33, 0.03, 0.34, 0.08, 0.04, "shade");
    this.icon("battery", 0.365, 0.07, 0.05);
    rect(0.4, 0.052, 0.245, 0.036, 0.018, "tread");
    if part > 0.06 { rect(0.404, 0.056, 0.237 * part, 0.028, 0.014, if part < 0.3 && (part > 0.15 || (this.time * 6.0).to_int() % 2 == 0) { "warn" } else { "good" }); }
    rect(0.7, 0.03, 0.27, 0.08, 0.04, if this.cargo.len() >= this.room() { "warn" } else { "shade" });
    this.icon("hold", 0.742, 0.071, 0.055);
    text(this.cargo.len() + "/" + this.room(), 0.865, 0.071, 0.046, "light");
    if this.phase == "dig" {
        // The tiles brought up from here, or on their way
        if this.site <= 8 { rect(0.79, 0.125, 0.18, 0.09, 0.04, "shade"); for t in 0..2 { let x = 0.838 + t * 0.083; if this.marks[t] == () || this.bag.contains(t) { draw_tile(x, 0.17, 0.06, t == 0); } else { frame(x - 0.028, 0.142, 0.056, 0.056, 0.008, 0.005, "stick"); } } }
        if this.key { rect(0.69, 0.125, 0.085, 0.09, 0.04, "shade"); draw_key(0.728, 0.17, 0.066); }
        if this.talking() { this.draw_talk(); return; }
        if this.at_top() {
            rect(0.19, 0.125, 0.47, 0.07, 0.035, "shade"); text(this.name, 0.425, 0.161, 0.042, "light");
            draw_map_button(#{ x: 0.03, y: 0.125, w: 0.13, h: 0.13 });
        }
        if this.y > 0.5 { rect(0.39, 0.125, 0.22, 0.055, 0.027, "shade"); text((this.y.round().to_int() + 1) + " m of " + this.ground.len(), 0.5, 0.154, 0.034, "light"); }
        if this.at_top() {
            for i in 0..4 {
                let id = upgrades()[i];
                let x = 0.03 + i * 0.238;
                let cost = this.price(id);
                if demo() && this.auto != () && this.auto.buy == id { rect(x - 0.012, 1.218, 0.25, 0.314, 0.045, "gold"); }
                rect(x, 1.23, 0.226, 0.29, 0.035, "panel");
                this.icon(id, x + 0.113, 1.292, 0.082);
                text(named(id), x + 0.113, 1.367, 0.042, "ink");
                for k in 0..6 { plain_oval(x + 0.028 + k * 0.029, 1.394, 0.021, 0.021, if k < this[id] { "button" } else { "off" }); }
                rect(x + 0.02, 1.432, 0.186, 0.068, 0.028, if cost > 0 && this.coins >= cost { "good" } else { "off" });
                if cost == 0 { text("Full", x + 0.113, 1.467, 0.04, "light"); } else { oval(x + 0.032, 1.449, 0.034, 0.034, "gold"); text("" + cost, x + 0.125, 1.467, 0.04, "light"); }
            }
        }
        if this.stick != () {
            this.draw_stick();
        } else if this.trips == 0 && this.y < 0.0 && this.site == 1 { hint("Slide down to dig", 1.025); }
    } else if this.wait <= 0.0 {
        rect(0.05, 0.72, 0.9, 0.8, 0.06, "shade");
        rect(0.07, 0.74, 0.86, 0.76, 0.05, "panel");
        text(if demo() { "The treasure is found!" } else { "You found the treasure!" }, 0.5, 0.83, 0.062, "button");
        this.draw_chest(0.36, 1.06, 0.2);
        goo(#{ name: "cheer", x: 0.52, y: 0.93, size: 0.22, color: "hero", mood: "joy" });
        text("+" + counted(this.prize(), "coin"), 0.5, 1.26, 0.056, "ink");
        rect(0.36, 1.36, 0.55, 0.13, 0.05, "button");
        text("Site " + (this.site + 1), 0.635, 1.425, 0.056, "light");
        rect(0.09, 1.36, 0.23, 0.13, 0.05, "good");
        text("Map", 0.205, 1.425, 0.05, "light");
    }
}
