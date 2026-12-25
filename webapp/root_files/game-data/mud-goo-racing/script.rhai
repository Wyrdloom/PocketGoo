// Mud & Goo Racing. The whole track is seen from above. A track is a loop of `points` in `content`, each [x, z, height, kind],
// with what the ground is from there to the next (dirt, mud, water, bumps, jump, ice, or bridge). `lay_out` turns it into
// `path`: about a hundred short pieces, each [x, y, z, way x, way z, kind, long, bend]. A vehicle keeps the number of the
// piece it's on, so a road can cross over itself.
// Vehicles are built from parts (`parts` in `content`). `h` is which way one points: ahead is -sin h, -cos h.
// `cars` are those in the race: the first `players` of them are people, and the rest drive themselves.

fn theme() { #{ button: "#2f7de0", good: "#2f9e55", star: "#ffc83d", path: "#e6b980" } }

fn start(puzzle) {
    let game = #{
        screen: "map", track: 1, stars: [], reached: 1, season: 1, players: 1, rivals_on: true, own_gas: false, made: content("made"), seen: clock(), talk: [], said: 0, told: [], quiet: 0.0, time: 0.0,
        shops: [new_garage(0), new_garage(1)], who: 0, tab: 0, auto: false,
        people: 0, tries: 0, note: "", noted: 0.0, stars_now: 0, wide: 1.95, land: #{}, laps: 4, named: "", rails: [], fans: [], stands: [], cheers: 0.0, some: [], bars: [], path: [], pools: [], cars: [], kits: [], lag: 0.0, blobs: [], drops: [], puffs: [], marks: [], coins: [], laid: 0, wait: 0.0, race: 0.0, over: 0.0, late: 0.0, order: [], was: [#{}, #{}], tap: [#{}, #{}], pay: [], lead: 0.0
    };
    game.look_up();
    game.show_track(1);
    game.tell("start");
    game
}

// A saved game, opened again. What's worked out from the tracks and parts is worked out anew, as those may have changed.
// A race that was going on starts again from the line.
fn catch_up() {
    this.made = content("made");
    if this.own_gas == () { this.own_gas = false; }
    this.laid = 0; this.cheers = 0.0;
    this.look_up();
    let was = this.screen;
    if was == "race" { this.screen = "race"; this.set_grid(); }
    else if was != "garage" { this.show_track(this.track); }
    else { this.people = 0; this.set_grid(); this.some = this.offers(); this.bars = marks_of(this.shops[this.who].build); }
}

fn new_garage(n) {
    #{ coins: 0, own: ["framelight", "bodybuggy", "driveroad", "enginesmall", "springssoft", "frontblob", "backpuddle"],
       build: #{ frame: "light", body: "buggy", drive: "road", engine: "small", springs: "soft", front: "blob", back: "puddle", color: ["sky", "rose"][n], stripe: 0, hood: 0 } }
}

fn look_up() { this.rails = []; let lands = content("lands"); for t in content("tracks") { this.rails.push([lands[t.land].rail, t.name]); } }
fn track_of(n) { let all = content("tracks"); all[(n - 1) % all.len()] }
fn luck(n) { let v = sin(n * 12.9898 + 4.1) * 43758.5453; v - v.floor() }
fn part_of(slot, id) { for p in content("parts")[slot] { if p.id == id { return p; } } content("parts")[slot][0] }

/* ---- The track ---- */

fn lay_out(n) {
    let track = track_of(n);
    // (Kept here, as asking `content` for them copies all of them each time)
    this.wide = track.wide * 1.0; this.land = content("lands")[track.land]; this.laps = track.laps; this.named = track.name;
    let pts = track.points;
    let count = pts.len();
    // A smooth curve through the points, in small steps
    let fine = [];
    for i in 0..count {
        let a = pts[(i + count - 1) % count]; let b = pts[i]; let c = pts[(i + 1) % count]; let d = pts[(i + 2) % count];
        for k in 0..12 {
            let t = k / 12.0;
            let at = [];
            for j in 0..3 {
                at.push(0.5 * (2.0 * b[j] + (c[j] - a[j]) * t + (2.0 * a[j] - 5.0 * b[j] + 4.0 * c[j] - d[j]) * t * t + (3.0 * b[j] - a[j] - 3.0 * c[j] + d[j]) * t * t * t));
            }
            at.push(b[3]);
            fine.push(at);
        }
    }
    let whole = 0.0;
    let m = fine.len();
    for i in 0..m { let a = fine[i]; let b = fine[(i + 1) % m]; whole += distance(a[0], a[1], b[0], b[1]); }
    // The same in pieces of one length
    let pieces = (whole / 0.75).round().to_int();
    let step = whole / pieces;
    let rows = [];
    let left = 0.0;
    for i in 0..m {
        let a = fine[i]; let b = fine[(i + 1) % m];
        let far = distance(a[0], a[1], b[0], b[1]);
        while left < far && rows.len() < pieces {
            let t = left / far;
            rows.push([a[0] + (b[0] - a[0]) * t, max(a[2] + (b[2] - a[2]) * t, 0.0), a[1] + (b[1] - a[1]) * t, a[3]]);
            left += step;
        }
        left -= far;
    }
    let n2 = rows.len();
    // Bumps, ramps, and dips
    let i = 0;
    let began = 0;
    let from = 0;
    while rows[from][3] == rows[(from + n2 - 1) % n2][3] && from < n2 - 1 { from += 1; }
    this.pools = [];
    while i < n2 {
        let kind = rows[(from + i) % n2][3];
        let long = 0;
        while i + long < n2 && rows[(from + i + long) % n2][3] == kind { long += 1; }
        for k in 0..long {
            let r = (from + i + k) % n2;
            switch kind {
                "bumps" => { if k > 0 { rows[r][1] += [0.0, 0.3, 0.3][k % 3]; } }
                "jump" => { rows[r][1] += 0.95 * k / max(long - 1, 1); }
                "water" => { if k > 0 && k < long { rows[r][1] -= if k == 1 || k == long - 1 { 0.22 } else { 0.4 }; } }
                _ => {}
            }
        }
        if kind == "water" {
            let a = rows[(from + i) % n2]; let b = rows[(from + i + long) % n2];
            this.pools.push([(a[0] + b[0]) / 2.0, (a[2] + b[2]) / 2.0, distance(a[0], a[2], b[0], b[2]), atan(a[0] - b[0], a[2] - b[2])]);
        }
        i += long;
    }
    this.path = [];
    for i in 0..n2 {
        let a = rows[i]; let b = rows[(i + 1) % n2]; let c = rows[(i + 2) % n2];
        let long = distance(a[0], a[2], b[0], b[2]);
        let on = distance(b[0], b[2], c[0], c[2]);
        let x = (b[0] - a[0]) / long; let z = (b[2] - a[2]) / long;
        let x2 = (c[0] - b[0]) / on; let z2 = (c[2] - b[2]) / on;
        // (Above 0 where it bends to the right)
        this.path.push([a[0], a[1], a[2], x, z, a[3], long, atan(x * z2 - z * x2, x * x2 + z * z2)]);
    }
    // Goos who come to watch: on benches where there's room for one, and by themselves
    this.fans = []; this.stands = [];
    for k in 0..90 {
        let bench = k < 60; if bench && this.stands.len() > 3 { continue; }
        let i = (luck(k * 4.4 + n) * n2).to_int();
        let s = if k % 2 == 0 { 1.0 } else { -1.0 };
        let p = this.path[i]; let far = this.wide + if bench { 1.15 } else { 1.35 };
        let x = p[0] - p[4] * s * far; let z = p[2] + p[3] * s * far;
        if this.fans.len() > 4 || p[1] > 0.8 || abs(x) > if bench { 5.2 } else { 6.0 } || z < -9.0 || z > 9.5 || !this.is_clear(x, z, -1, far - 0.25) { continue; }
        // (Both ends of a bench are clear of the road too)
        if bench && !(this.is_clear(x + p[3] * 2.0, z + p[4] * 2.0, -1, far - 0.3) && this.is_clear(x - p[3] * 2.0, z - p[4] * 2.0, -1, far - 0.3)) { continue; }
        if this.taken(x, z, if bench { 5.0 } else { 2.0 }) { continue; }
        let one = [x, z, atan(p[0] - x, p[2] - z) * 57.29578, k]; if bench { this.stands.push(one); } else { this.fans.push(one); }
    }
    this.laid = n;
}

// Whether somebody who watches is near a place
fn taken(x, z, far) {
    for f in this.fans { if distance(f[0], f[1], x, z) < far { return true; } }
    for f in this.stands { if distance(f[0], f[1], x, z) < max(far, 2.9) { return true; } }
    false
}

// How high the ground is on a piece, part of the way along it
fn ground(i, part) { let n = this.path.len(); let a = this.path[i][1]; a + (this.path[(i + 1) % n][1] - a) * part }
// A place on the road: [x, y, z, turn], so far along and to its right
fn road_at(i, part, side) {
    let p = this.path[i];
    [p[0] + p[3] * p[6] * part - p[4] * side, this.ground(i, part), p[2] + p[4] * p[6] * part + p[3] * side, atan(-p[3], -p[4])]
}

/* ---- A demo ---- */
// It plays the cup from the first race, season after season, against rivals at their best: it reads what's said, buys the
// build that suits each track, paints it, and races. `auto` drives, fires, drops, and boosts
fn demo_on(seconds) {
    if this.demoing != true {
        this.demoing = true; this.auto = true; this.players = 1; this.who = 0; this.own_gas = false; this.talk = []; this.told = [];
        this.season = max(this.season, 4); this.reached = 1; this.stars = []; this.tries = 0; this.shops[0].coins = 9000;
        this.todo = []; this.shown = 0.0;
        this.show_track(1); this.tell("start");
        return;
    }
    if this.talking() { if line_lasted() > 2.2 { this.go_on(); } return; }
    if this.screen == "race" { this.shown = 0.0; return; }
    this.shown += seconds;
    switch this.screen {
        "map" => if this.shown > 2.0 { this.shown = 0.0; this.plan_garage(); this.on_spot("garage"); }
        "garage" => if this.shown > 0.9 {
            this.shown = 0.0;
            if this.todo == () || this.todo.len() == 0 { this.on_spot("race"); return; }
            let next = this.todo.remove(0);
            this.on_spot(next);
        }
        "end" => if this.shown > 4.5 {
            this.shown = 0.0;
            // (On to the next race, won or lost)
            if this.track >= this.rails.len() { this.new_season(); return; }
            this.track += 1; this.reached = max(this.reached, this.track);
            this.plan_garage(); this.on_spot("garage");
        }
        _ => {}
    }
}
// What it presses in the garage before the race: a ready-made build, the largest engine, and new paint
fn plan_garage() {
    // (Which ready-made build for each track, chosen by racing them all)
    let set = [0, 1, 0, 2, 1, 3, 2, 3][(this.track - 1) % 8];
    let n = this.season + this.track;
    this.todo = ["slot0", "part" + set, "slot4", "part2", "slot8", "color" + n % content("paints").len(), "stripe" + n % 4, "hood" + (1 + n % (content("hoods").len() - 1)), "race"];
}

/* ---- A race ---- */

// What stays the same all race about a vehicle. What changes is in `cars`, which has only numbers and words, to be quick.
fn kit_of(build, who, name, look) {
    let frame = part_of("frame", build.frame); let body = part_of("body", build.body); let drive = part_of("drive", build.drive);
    let engine = part_of("engine", build.engine); let springs = part_of("springs", build.springs);
    let weight = frame.weight + body.weight + drive.weight;
    // (A heavy build needs a larger engine to be as quick)
    let push = engine.push / (0.62 + weight * 0.38);
    let shots = [part_of("front", build.front).shots + frame.room, part_of("back", build.back).shots + frame.room, 2];
    #{ name: name, build: build, look: look, human: who, weight: weight, top: 7.7 * drive.top * (0.86 + 0.14 * push) * engine.top, pull: 7.6 * drive.pull * push, grip: drive.grip * springs.grip, turn: drive.turn, idle: if build.drive == "tracks" { 0.75 } else { 0.3 },
       ground: drive.ground, hop: springs.hop, land: springs.land, float: build.drive == "hover", most: body.armor, shots: shots, skill: 1.0, front: build.front, back: build.back }
}
fn car_of(kit) {
    #{
        human: kit.human, weight: kit.weight, top: kit.top, pull: kit.pull, grip: kit.grip, turn: kit.turn, idle: kit.idle, hop: kit.hop, land: kit.land, float: kit.float, most: kit.most, hp: kit.most, shots: kit.shots, skill: kit.skill,
        x: 0.0, y: 0.0, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, h: 0.0, spin: 0.0, steer: 0.0, i: 0, was_i: 0, part: 0.0, side: 0.0, laps: -1, up: false, tilt: 0.0, roll: 0.0, squash: 0.0, place: 1,
        boost: 0.0, slip: 0.0, whirl: 0.0, bubble: 0.0, out: 0.0, safe: 0.0, bump: 0.0, load: 0.0, think: 0.0, lane: 0.0, done: 0, got: 0, mood: "", feel: 0.0, dust: 0.0
    }
}

fn begin_race() {
    this.screen = "race"; this.people = this.players;
    this.set_grid();
    this.tell("race" + this.track);
}
// Shows a track, with the rivals practising on it, until a race begins
fn show_track(n) {
    this.track = n; this.screen = "map"; this.people = 0;
    this.set_grid();
}

fn set_grid() {
    if this.laid != this.track { this.lay_out(this.track); }
    this.wait = if this.people > 0 { 3.3 } else { 0.4 }; this.race = 0.0; this.over = 0.0; this.late = 0.0; this.order = []; this.pay = []; this.lead = 0.0; this.lag = 0.0;
    this.blobs = []; this.drops = []; this.puffs = []; this.marks = [];
    this.was = [#{}, #{}]; this.tap = [#{}, #{}];
    this.cars = []; this.kits = [];
    let track = track_of(this.track);
    for p in 0..this.people { this.kits.push(kit_of(this.shops[p].build, p, [if demo() { "Blue" } else { "You" }, "Player 2"][p], content("drivers")[p])); }
    let all = content("rivals");
    if this.people < 2 || this.rivals_on {
        for k in 0..(4 - this.people) {
            // (The land's own rival first, then others)
            let one = all[(track.rival + k) % all.len()];
            let level = min((this.track - 1) / 2 + (this.season - 1) * 2, one.builds.len() - 1);
            let kit = kit_of(one.builds[level], -1, one.name, one);
            // (They go easier on somebody who has come last here a few times)
            kit.skill = setting("skill") + this.track * setting("harder") + min(this.season - 1, 3) * 0.025 + (if k == 0 { 0.02 } else { 0.0 }) - (track.ease ?? 0.0) - min(this.tries, 6) * 0.03;
            this.kits.push(kit);
        }
    }
    // (A demo's driver is as quick as the best rival)
    if demo() && this.people == 1 { this.kits[0].skill = 1.16; }
    for kit in this.kits { this.cars.push(car_of(kit)); }
    // The last on the grid are the people, side by side
    let n = this.path.len();
    let count = this.cars.len();
    for c in 0..count {
        let place = count - 1 - c;
        let i = (n - 3 - place / 2 * 3) % n;
        let side = if place % 2 == 0 { 0.85 } else { -0.85 };
        let at = this.road_at(i, 0.0, side);
        this.cars[c].x = at[0]; this.cars[c].y = at[1]; this.cars[c].z = at[2]; this.cars[c].h = at[3]; this.cars[c].i = i; this.cars[c].side = side; this.cars[c].lane = side;
    }
    this.coins = [];
    for c in track.coins { this.coins.push(#{ i: (c[0] * n).to_int() % n, side: c[1], kind: if c.len() > 2 { c[2] } else { "coin" }, back: 0.0 }); }
}

// What a person wants: [steer, brake, fire, drop, boost]. In a race for one, either side's keys work.
fn wants(p) {
    let one = this.people == 1;
    let left = pressing("left" + p); let right = pressing("right" + p); let slow = pressing("slow" + p);
    let now = [pressing("fire" + p), pressing("drop" + p), pressing("boost" + p)];
    let up = if this.own_gas { ["", "r", ""] } else { ["ArrowUp", "w", "2:ArrowUp"] };
    let other = [["a", "d", "s", "q", "e", up[1]], ["2:ArrowLeft", "2:ArrowRight", "2:ArrowDown", "2:/", "2:.", "2: "], ["", "", "", "", "", up[2]], ["", "", "", "", "", "r"]];
    let sets = if p == 0 { [["ArrowLeft", "ArrowRight", "ArrowDown", "/", ".", " "], ["", "", "", "Enter", ",", up[0]]] } else { other };
    if one { sets += other; }
    for s in sets {
        if held(s[0]) { left = true; } if held(s[1]) { right = true; } if held(s[2]) { slow = true; }
        for k in 0..3 { if held(s[3 + k]) { now[k] = true; } }
    }
    // (Up, or W, is the gas for somebody who wants to drive that themselves, and a boost otherwise)
    let gas = !this.own_gas || pressing("gas" + p);
    if this.own_gas {
        let ups = if one { ["ArrowUp", "w", "2:ArrowUp"] } else if p == 0 { ["ArrowUp"] } else { ["w", "2:ArrowUp"] };
        for key in ups { if held(key) { gas = true; } }
    }
    // (A tap can come and go between two frames, so those are kept until the next)
    let does = [];
    for k in 0..3 { let key = "k" + k; let tapped = this.tap[p][key] == true; does.push(tapped || (now[k] && this.was[p][key] != true)); this.was[p][key] = now[k]; this.tap[p][key] = false; }
    [if left == right { 0.0 } else if left { 1.0 } else { -1.0 }, slow, does[0], does[1], does[2], gas]
}
fn note_tap(p, k) { let key = "k" + k; if this.was[p][key] != true { this.tap[p][key] = true; } }

fn race_key(key) {
    let two = key.starts_with("2:");
    let bare = if two { key.sub_string(2) } else { key };
    let right = ["/", ".", " "].index_of(bare);
    let left = ["q", "e", "w"].index_of(bare);
    if bare == "r" { left = 2; }
    if this.own_gas && (bare == "ArrowUp" || bare == "w") { return; }
    if key == "Enter" || key == "ArrowUp" || key == "," { this.note_tap(0, switch key { "Enter" => 0, "," => 1, _ => 2 }); return; }
    if bare == "ArrowUp" { this.note_tap(this.people - 1, 2); return; }
    if right >= 0 { this.note_tap(if two { this.people - 1 } else { 0 }, right); }
    if left >= 0 { this.note_tap(this.people - 1, left); }
}

// How a rival drives: it looks for a place ahead on the road and turns to it
fn drives(k) {
    let c = this.cars[k];
    let n = this.path.len();
    let speed = distance(0, 0, c.vx, c.vz);
    let j = (c.i + 3 + (speed * 0.34).to_int()) % n;
    let bend = this.path[j][7] + this.path[(j + 2) % n][7] + this.path[(j + 4) % n][7];
    // (The inside of a bend, or its own lane)
    let side = limit(c.lane + bend * 2.6, 0.75 - this.wide, this.wide - 0.75);
    let p = this.path[j];
    let off = turn_to(c.h + c.spin * 0.12, atan(c.x - p[0] + p[4] * side, c.z - p[2] - p[3] * side));
    [limit(off * 3.2, -1.0, 1.0), abs(off) > 1.0 && speed > 5.0, false, false, false, true]
}
// The shorter way from one angle to another
fn turn_to(from, to) { let d = to - from; d - (d / 6.2831853).round() * 6.2831853 }

// What a rival fires, drops, and boosts. It thinks about it every second or so.
fn uses(k, seconds) {
    this.cars[k].think -= seconds;
    if this.cars[k].think > 0.0 || this.race < 2.5 { return (); }
    this.cars[k].think = 0.55 + random() * 0.9;
    this.cars[k].lane = random() * 2.2 - 1.1;
    let c = this.cars[k];
    let n = this.path.len();
    let fire = false; let drop = false;
    for j in 0..this.cars.len() {
        if j == k || this.cars[j].out > 0.0 || this.cars[j].safe > 0.0 { continue; }
        let gap = (this.cars[j].i - c.i + n + n / 2) % n - n / 2;
        if gap > 1 && gap < 11 && abs(turn_to(c.h, atan(c.x - this.cars[j].x, c.z - this.cars[j].z))) < 0.3 { fire = true; }
        if gap < -1 && gap > -8 { drop = true; }
    }
    let straight = 0.0;
    for a in 2..8 { straight += abs(this.path[(c.i + a) % n][7]); }
    [fire && random() < 0.65, drop && random() < 0.4, straight < 0.25 && random() < 0.35]
}

fn on_frame(seconds) {
    // (Back from being away in the middle of a race, there's time to look around first)
    let now = clock();
    if now - this.seen > 5 && this.screen == "race" && this.race > 0.0 { this.wait = 3.0; }
    this.seen = now;
    this.time += seconds;
    if demo() { this.demo_on(seconds); }
    if this.talk_frame(seconds) { return true; }
    if this.noted > 0.0 { this.noted -= seconds; }
    if this.screen != "race" && this.screen != "map" { return true; }
    // (Always in steps of one length, so a race goes the same way on every device. Between them things are drawn a little
    // further on, by `lag`)
    this.lag += seconds;
    while this.lag >= 0.03 { this.lag -= 0.03; this.race_on(0.03); if this.screen == "end" { this.lag = 0.0; } }
    true
}

fn race_on(seconds) {
    this.puffs_on(seconds);
    if this.wait > 0.0 {
        let was = this.wait.ceiling();
        this.wait -= seconds;
        if this.wait <= 0.0 { this.wait = 0.0; sound("go"); } else if this.wait.ceiling() != was { sound("tick"); }
        // (Weapons and boosts wait for the start)
        for p in 0..this.people { this.wants(p); }
        return;
    }
    this.race += seconds; this.cheers = max(this.cheers - seconds, 0.0);
    for k in 0..this.cars.len() {
        if this.cars[k].out > 0.0 { this.come_back(k, seconds); continue; }
        let person = this.cars[k].human >= 0 && !this.auto && this.cars[k].done == 0;
        let want = if person { this.wants(this.cars[k].human) } else { this.drives(k) };
        if !person && this.cars[k].done == 0 { let w = this.uses(k, seconds); if w != () { want[2] = w[0]; want[3] = w[1]; want[4] = w[2]; } }
        this.move_car(k, want, person, seconds);
        if this.race > 0.8 && (want[2] || want[3] || want[4]) { this.use_weapons(k, want); }
    }
    this.bump_cars();
    if this.blobs.len() > 0 { this.blobs_on(seconds); }
    if this.drops.len() > 0 { this.drops_on(seconds); }
    this.coins_on(seconds);
    let was = []; for k in 0..this.people { was.push(this.cars[k].place); }
    this.places();
    for k in 0..this.people { if this.cars[k].place < was[k] && this.race > 2.0 { this.cheers = 1.4; if this.cars[k].place == 1 { this.noise("cheer"); } } }
    // It ends when everybody watching is done
    let still = false;
    for k in 0..max(this.people, 1) { if this.cars[k].done == 0 { still = true; } }
    // (Once all the rivals are home, whoever is left has a while to finish, and then the race is called)
    if still && this.people > 0 {
        let home = 0;
        for k in this.people..this.cars.len() { if this.cars[k].done > 0 { home += 1; } }
        if home > 0 && home == this.cars.len() - this.people { this.late += seconds; if this.late > 14.0 { this.end_race(); } }
    }
    if !still { this.over += seconds; if this.over > 1.8 { if this.people > 0 { this.end_race(); } else { this.set_grid(); } } }
}

// A vehicle that was splat pulls itself together again where it was
fn come_back(k, seconds) {
    if this.cars[k].human >= 0 { this.wants(this.cars[k].human); }
    this.cars[k].out -= seconds;
    if this.cars[k].out > 0.0 { return; }
    let c = this.cars[k];
    let at = this.road_at(c.i, c.part, 0.0);
    c.x = at[0]; c.y = at[1] + 0.6; c.z = at[2]; c.h = at[3]; c.vx = 0.0; c.vz = 0.0; c.vy = 0.0; c.spin = 0.0; c.hp = c.most; c.safe = 2.2; c.whirl = 0.0; c.slip = 0.0;
    this.cars[k] = c;
    this.noise("back");
}

fn new_lap(k) {
    let laps = this.laps;
    let c = this.cars[k];
    this.cars[k].shots = this.kits[k].shots;
    if c.laps >= laps && c.done == 0 {
        this.order.push(k);
        let place = this.order.len();
        this.cars[k].done = place;
        this.cars[k].mood = if place == 1 { "joy" } else { "happy" }; this.cars[k].feel = 99.0;
        if c.human >= 0 { this.cheers = 4.0; sound("cheer"); sound(if place == 1 { "win" } else { "lap" }); this.say_at(c, nth(place) + "!", 0.11, "gold"); }
    } else if c.human >= 0 && c.done == 0 { sound("lap"); this.cheers = 2.0; if c.laps == laps - 1 { rise("Last lap!", 0.5, 0.7, 0.1, "light"); } }
}
fn nth(n) { n.to_string() + switch n { 1 => "st", 2 => "nd", 3 => "rd", _ => "th" } }

// (Called on a vehicle)
fn feels(mood, long) { if this.feel < 50.0 { this.mood = mood; this.feel = long; } }

fn move_car(k, want, person, seconds) {
    let c = this.cars[k];
    let n = this.path.len();
    let p = this.path[c.i];
    let after = this.path[(c.i + 1) % n][1];
    if c.boost > 0.0 { c.boost -= seconds; } if c.slip > 0.0 { c.slip -= seconds; } if c.whirl > 0.0 { c.whirl -= seconds; } if c.bubble > 0.0 { c.bubble -= seconds; }
    if c.safe > 0.0 { c.safe -= seconds; } if c.bump > 0.0 { c.bump -= seconds; } if c.load > 0.0 { c.load -= seconds; }
    if c.feel > 0.0 { c.feel -= seconds; if c.feel <= 0.0 { c.mood = ""; } }
    let kind = if c.up { "air" } else { p[5] };
    let fx = -sin(c.h); let fz = -cos(c.h);
    let on = c.vx * fx + c.vz * fz;          // ahead
    let across = c.vz * fx - c.vx * fz;      // to its right
    let rule = if c.up { [1.0, 1.0] } else { this.kits[k].ground[kind] };
    // Steering
    let steer = want[0];
    let off = turn_to(c.h, atan(-p[3], -p[4]) - limit(p[7] * 2.0, -0.3, 0.3));
    if person && steer == 0.0 { steer = limit(off * 0.8, -0.28, 0.28); }
    // (Pointing the wrong way, it comes around by itself)
    if abs(off) > 1.75 { steer = if off > 0.0 { 1.0 } else { -1.0 }; }
    c.steer += limit(steer - c.steer, -9.0 * seconds, 9.0 * seconds);
    let to = c.steer * c.turn * limit(abs(on) / 3.2, c.idle, 1.0) * (if c.up { 0.35 } else { 1.0 });
    if c.whirl > 0.0 { to = 11.0; }
    c.spin += limit(to - c.spin, -22.0 * seconds, 22.0 * seconds);
    c.h += c.spin * seconds;
    if !c.up {
        // Sliding. Some of what's lost across comes back as going ahead
        let hold = c.grip * rule[1] * (if c.slip > 0.0 { 0.12 } else { 1.0 }) * (1.0 - 0.38 * abs(c.steer) * limit(on / 8.0, 0.0, 1.0));
        let keep = 1.0 / (1.0 + hold * seconds);
        let lost = abs(across) * (1.0 - keep);
        across *= keep;
        let top = c.top * rule[0];
        if !person { top *= c.skill + if this.auto || this.people != 1 { 0.0 } else { limit(this.lead - (c.laps * n + c.i), -26.0, 26.0) * 0.0038 }; }
        if c.boost > 0.0 { top *= 1.42; }
        if c.bubble > 0.0 { top *= 0.45; }
        if c.done > 0 { top *= 0.7; }
        if want[1] { top *= if this.own_gas && person { 0.0 } else { 0.35 }; } else if !want[5] { top = min(top, max(on - 3.5 * seconds, 0.0)); }
        if c.whirl > 0.0 { top *= 0.5; }
        let pull = c.pull * (if c.boost > 0.0 { 2.6 } else { 1.0 }) * (0.55 + 0.45 * rule[0]);
        let more = if on < top { min(pull * (1.0 - 0.55 * limit(on / top, 0.0, 1.0)) * seconds, top - on) } else { max(-9.0 * seconds, top - on) };
        // (Uphill is harder)
        on += more + lost * 0.45 - (after - p[1]) / p[6] * 3.0 * seconds;
        c.vx = fx * on - fz * across; c.vz = fz * on + fx * across;
        if abs(across) > 2.4 && !c.float && kind != "water" { this.mark(k, c.x, c.z, c.vx, c.vz, p[1]); }
        c.dust -= seconds * (0.6 + abs(across) * 0.8 + on * 0.12);
        if c.dust < 0.0 { c.dust = 0.32; this.puff(c.x - fx * 0.8, c.y + 0.1, c.z - fz * 0.8, switch kind { "mud" => "mud", "water" => "splash", "ice" => "snow", _ => "dust" }, if kind == "water" || kind == "mud" { 2.4 } else { 0.8 }); }
    }
    let x = c.x + c.vx * seconds; let z = c.z + c.vz * seconds;
    // Which piece of the road it's on now
    let i = c.i;
    let part = c.part;
    for tries in 0..4 {
        let along = (x - p[0]) * p[3] + (z - p[2]) * p[4];
        if along > p[6] { let q = this.path[(i + 1) % n]; part = 1.0; if (x - q[0]) * q[3] + (z - q[2]) * q[4] >= 0.0 { i = (i + 1) % n; p = q; part = 0.0; continue; } }
        else if along < 0.0 { let q = this.path[(i + n - 1) % n]; part = 0.0; if (x - q[0]) * q[3] + (z - q[2]) * q[4] <= q[6] { i = (i + n - 1) % n; p = q; continue; } }
        else { part = along / p[6]; }
        break;
    }
    let side = (z - p[2]) * p[3] - (x - p[0]) * p[4];
    // The edges
    let edge = this.wide - 0.62;
    if abs(side) > edge {
        let s = if side > 0.0 { 1.0 } else { -1.0 };
        let over = abs(side) - edge;
        // (To the right of the road is -way z, way x)
        x += p[4] * s * over; z -= p[3] * s * over; side = edge * s;
        // (The bumpers turn a nose that points into them back along the road, so nobody can stay pinned there)
        let into = turn_to(c.h, atan(-p[3], -p[4])) * s;
        if into > 0.4 { c.h += min(into - 0.4, 6.0 * seconds) * s; }
        let out = (c.vz * p[3] - c.vx * p[4]) * s;
        if out > 0.0 {
            c.vx += p[4] * s * out * 1.35; c.vz -= p[3] * s * out * 1.35;
            c.vx *= 1.0 - 1.1 * seconds; c.vz *= 1.0 - 1.1 * seconds;
            if out > 2.2 && c.bump <= 0.0 { c.bump = 0.35; c.vx *= 0.9; c.vz *= 0.9; if c.human >= 0 { sound("bump"); shake(0.12); } this.puff(x - p[4] * s * 0.6, c.y + 0.3, z + p[3] * s * 0.6, "dust", 1.6); }
        }
    }
    // Up and down
    after = this.path[(i + 1) % n][1];
    let floor = p[1] + (after - p[1]) * part + if c.bubble > 0.0 { 0.9 } else { 0.0 };
    c.vy -= 17.0 * seconds;
    c.y += c.vy * seconds;
    if c.y <= floor {
        let hard = -c.vy;
        if c.up && hard > 3.0 {
            c.squash = min(hard * 0.05, 0.4);
            let keep = 1.0 - c.land * limit((hard - 3.0) / 6.0, 0.0, 1.0);
            c.vx *= keep; c.vz *= keep;
            if c.human >= 0 { sound("land"); }
            for a in 0..2 { this.puff(x + a * 0.4, floor, z, if p[5] == "water" { "splash" } else { "dust" }, 2.0); }
        }
        c.y = floor;
        c.vy = limit((after - p[1]) / p[6] * (c.vx * p[3] + c.vz * p[4]) * c.hop, 0.0, 7.5);
        c.up = false;
    } else if c.y > floor + 0.12 {
        if !c.up && c.vy > 2.6 { c.feels("surprised", 0.8); if c.human >= 0 { sound("jump"); } }
        c.up = true;
    }
    // How it leans, for show
    let slope = if c.up { limit(c.vy * 0.07, -0.35, 0.4) } else { atan(after - p[1], p[6]) * (fx * p[3] + fz * p[4]) };
    c.tilt += limit(slope - c.tilt, -6.0 * seconds, 6.0 * seconds);
    c.roll += limit(limit(c.spin * on * 0.012, -0.3, 0.3) - c.roll, -2.5 * seconds, 2.5 * seconds);
    if c.squash > 0.0 { c.squash = max(c.squash - seconds * 1.4, 0.0); }
    // Past the line
    let lap = 0;
    if i < n / 4 && c.i > n * 3 / 4 { lap = 1; } else if c.i < n / 4 && i > n * 3 / 4 { lap = -1; }
    c.laps += lap;
    c.x = x; c.z = z; c.i = i; c.part = part; c.side = side;
    this.cars[k] = c;
    if lap == 1 && c.laps > 0 { this.new_lap(k); }
}

// Finds which piece of the road a flying thing is over, from the one it was over
fn follow(b) {
    let n = this.path.len();
    for tries in 0..4 {
        let p = this.path[b.i];
        let along = (b.x - p[0]) * p[3] + (b.z - p[2]) * p[4];
        if along > p[6] { b.i = (b.i + 1) % n; } else if along < -0.2 { b.i = (b.i + n - 1) % n; } else { b.part = limit(along / p[6], 0.0, 1.0); break; }
    }
    let p = this.path[b.i];
    b.side = (b.z - p[2]) * p[3] - (b.x - p[0]) * p[4];
    b
}

fn bump_cars() {
    let n = this.cars.len();
    for a in 0..n {
        for b in a + 1..n {
            if abs(this.cars[a].x - this.cars[b].x) > 1.3 || abs(this.cars[a].z - this.cars[b].z) > 1.3 { continue; }
            let c = this.cars[a]; let o = this.cars[b];
            if c.out > 0.0 || o.out > 0.0 || abs(c.y - o.y) > 0.9 { continue; }
            let dx = o.x - c.x; let dz = o.z - c.z;
            let far = distance(0, 0, dx, dz);
            if far > 1.3 || far < 0.001 { continue; }
            dx /= far; dz /= far;
            // The heavier one gives way less
            let mine = o.weight / (c.weight + o.weight);
            let push = 1.3 - far;
            c.x -= dx * push * mine; c.z -= dz * push * mine; o.x += dx * push * (1.0 - mine); o.z += dz * push * (1.0 - mine);
            let hit = (c.vx - o.vx) * dx + (c.vz - o.vz) * dz;
            if hit > 0.0 {
                c.vx -= dx * hit * 1.5 * mine; c.vz -= dz * hit * 1.5 * mine; o.vx += dx * hit * 1.5 * (1.0 - mine); o.vz += dz * hit * 1.5 * (1.0 - mine);
                if hit > 1.6 && (c.human >= 0 || o.human >= 0) && c.bump <= 0.0 { c.bump = 0.3; sound("bump"); }
            }
            this.cars[a] = c; this.cars[b] = o;
        }
    }
}

fn places() {
    let n = this.path.len();
    this.lead = -9999.0;
    let far = [];
    for k in 0..this.cars.len() { let on = this.cars[k].laps * n + this.cars[k].i + this.cars[k].part; if k < this.people { this.lead = max(this.lead, on); } far.push(if this.cars[k].done > 0 { 100000.0 - this.cars[k].done } else { on }); }
    for a in 0..far.len() { let place = 1; for b in 0..far.len() { if far[b] > far[a] { place += 1; } } this.cars[a].place = place; }
}

/* ---- Weapons, puddles, and coins ---- */

fn use_weapons(k, want) {
    let c = this.cars[k];
    let fx = -sin(c.h); let fz = -cos(c.h);
    if c.whirl > 0.0 || c.bubble > 0.0 { return; }
    if want[4] && c.shots[2] > 0 && c.boost <= 0.2 { c.shots[2] -= 1; c.boost = 1.15; c.feels("joy", 1.2); if c.human >= 0 { sound("boost"); } }
    if want[2] && c.shots[0] > 0 && c.load <= 0.0 && this.blobs.len() < 14 {
        c.shots[0] -= 1; c.load = 0.28;
        if c.human >= 0 { sound("fire"); }
        let kind = this.kits[k].front;
        for a in (if kind == "double" { [-0.17, 0.17] } else { [0.0] }) {
            let x = -sin(c.h + a); let z = -cos(c.h + a);
            let speed = 13.5 + max(c.vx * fx + c.vz * fz, 0.0) * 0.45;
            this.blobs.push(#{ x: c.x + x * 0.9, y: c.y + 0.65, z: c.z + z * 0.9, vx: x * speed, vz: z * speed, i: c.i, part: c.part, side: c.side, by: k, age: 0.0, kind: kind, bounces: if kind == "bouncy" { 4 } else { 0 } });
        }
    }
    if want[3] && c.shots[1] > 0 && c.load <= 0.0 && !c.up {
        c.shots[1] -= 1; c.load = 0.28;
        if c.human >= 0 { sound("drop"); }
        if this.drops.len() >= 10 { this.drops.remove(0); }
        this.drops.push(#{ x: c.x - fx * 1.1, y: this.ground(c.i, c.part), z: c.z - fz * 1.1, i: c.i, by: k, age: 0.0, kind: this.kits[k].back });
    }
    this.cars[k] = c;
}

// Hurt by something. The last hit splats it, for a moment.
fn hurt(j, much) {
    this.cars[j].hp -= much;
    if this.cars[j].hp > 0 { return false; }
    let c = this.cars[j];
    c.out = 1.5; c.hp = 0; c.boost = 0.0; c.bubble = 0.0; c.mood = "dizzy"; c.feel = 2.5;
    this.noise("splat");
    this.view(); let at = on_screen(c.x, c.y + 0.5, c.z);
    if at != () { burst(at.x, at.y, this.kits[j].build.color, 26); burst(at.x, at.y, "goo", 12); }
    for a in 0..5 { this.puff(c.x + sin(a * 1.257) * 0.5, c.y + 0.3, c.z + cos(a * 1.257) * 0.5, "smoke", 2.2); }
    if c.human >= 0 { shake(0.4); }
    this.say_at(c, "Splat!", 0.085, "light");
    this.cars[j] = c;
    true
}
fn say_at(c, words, size, color) { this.view(); let at = on_screen(c.x, c.y + 1.4, c.z); if at != () { rise(words, limit(at.x, 0.14, 0.86), max(at.y, 0.24), size, color); } }

fn blobs_on(seconds) {
    let left = [];
    for b in this.blobs {
        b.age += seconds;
        // It leans a little toward somebody just ahead
        for j in 0..this.cars.len() {
            if j == b.by { continue; }
            let o = this.cars[j];
            let dx = o.x - b.x; let dz = o.z - b.z; let far = distance(0, 0, dx, dz);
            if far < 4.5 && far > 0.1 && o.out <= 0.0 && dx * b.vx + dz * b.vz > far * 9.0 { b.vx += dx / far * 26.0 * seconds; b.vz += dz / far * 26.0 * seconds; }
        }
        b.x += b.vx * seconds; b.z += b.vz * seconds;
        b = this.follow(b);
        b.y += limit(this.ground(b.i, b.part) + 0.55 - b.y, -5.0 * seconds, 9.0 * seconds);
        let gone = b.age > 1.6;
        if abs(b.side) > this.wide - 0.1 {
            if b.bounces > 0 {
                b.bounces -= 1;
                let p = this.path[b.i]; let s = if b.side > 0.0 { 1.0 } else { -1.0 };
                let out = (b.vx * -p[4] + b.vz * p[3]) * s;
                if out > 0.0 { b.vx -= -p[4] * s * out * 2.0; b.vz -= p[3] * s * out * 2.0; }
            } else { gone = true; this.puff(b.x, b.y, b.z, "goo", 1.6); this.puff(b.x, b.y, b.z, "goo", 2.4); }
        }
        if !gone {
            for j in 0..this.cars.len() {
                let o = this.cars[j];
                if j == b.by || o.out > 0.0 || o.done > 0 || abs(o.y + 0.5 - b.y) > 1.0 || distance(o.x, o.z, b.x, b.z) > 0.95 { continue; }
                gone = true;
                for a in 0..3 { this.puff(b.x, b.y, b.z, "goo", 2.5); }
                if o.safe > 0.0 { break; }
                let ours = o.human >= 0 || this.cars[b.by].human >= 0;
                if ours { sound("hit"); }
                if b.kind == "bubble" { this.cars[j].bubble = 1.5; this.cars[j].feels("surprised", 1.5); }
                if !this.hurt(j, 1) && b.kind != "bubble" {
                    this.cars[j].whirl = 0.5; this.cars[j].vx = o.vx * 0.55 + b.vx * 0.12; this.cars[j].vz = o.vz * 0.55 + b.vz * 0.12; this.cars[j].feels("dizzy", 1.0);
                }
                if o.human >= 0 { shake(0.25); }
                break;
            }
        }
        if !gone { left.push(b); }
    }
    this.blobs = left;
}

fn drops_on(seconds) {
    let left = [];
    for d in this.drops {
        d.age += seconds;
        let gone = d.age > 24.0;
        for j in 0..this.cars.len() {
            let c = this.cars[j];
            if gone || c.up || c.out > 0.0 || c.safe > 0.0 || (d.by == j && d.age < 1.2) || abs(c.y - d.y) > 0.6 || distance(c.x, c.z, d.x, d.z) > 0.95 { continue; }
            let ours = c.human >= 0 || this.cars[d.by].human >= 0;
            if d.kind == "spring" {
                this.cars[j].vy = 8.2; this.cars[j].y = c.y + 0.15; this.cars[j].up = true; this.cars[j].vx = c.vx * 0.55; this.cars[j].vz = c.vz * 0.55; this.cars[j].spin = if d.x > c.x { 5.0 } else { -5.0 };
                this.cars[j].feels("surprised", 1.2); if ours { sound("spring"); } this.hurt(j, 1); gone = true;
            } else if !c.float && c.slip <= 0.0 {
                // (A hover skirt glides right over a puddle)
                this.cars[j].slip = if d.kind == "sticky" { 0.4 } else { 1.0 };
                if d.kind == "sticky" { this.cars[j].vx = c.vx * 0.25; this.cars[j].vz = c.vz * 0.25; this.hurt(j, 1); gone = true; } else { this.cars[j].whirl = 0.42; d.age += 9.0; }
                this.cars[j].feels("dizzy", 1.0); if ours { sound("slip"); }
                for a in 0..3 { this.puff(c.x, c.y + 0.1, c.z, "goo", 2.2); }
            }
        }
        if !gone { left.push(d); }
    }
    this.drops = left;
}

fn coins_on(seconds) {
    for i in 0..this.coins.len() {
        if this.coins[i].back > 0.0 { this.coins[i].back -= seconds; continue; }
        let c = this.coins[i];
        let at = this.road_at(c.i, 0.5, c.side);
        for j in 0..this.cars.len() {
            let o = this.cars[j];
            if o.out > 0.0 || abs(o.y - at[1]) > 1.1 || distance(o.x, o.z, at[0], at[2]) > 0.95 { continue; }
            if c.kind == "patch" { if o.hp >= o.most { continue; } this.cars[j].hp = o.hp + 1; if o.human >= 0 { sound("patch"); this.say_at(o, "Patched!", 0.055, "light"); } }
            else { this.cars[j].got = o.got + 10; if o.human >= 0 { sound("coin"); this.say_at(o, "+10", 0.06, "gold"); } }
            this.coins[i].back = if c.kind == "patch" { 12.0 } else { 8.0 };
            break;
        }
    }
}

/* ---- Dust, splashes, and tire marks ---- */

fn puff(x, y, z, kind, up) {
    if this.puffs.len() >= 34 { this.puffs.remove(0); }
    this.puffs.push([x + random() * 0.4 - 0.2, y, z + random() * 0.4 - 0.2, random() * 1.6 - 0.8, up * (0.7 + random() * 0.6), random() * 1.6 - 0.8, 0.0, kind]);
}
fn puffs_on(seconds) {
    let left = [];
    for p in this.puffs {
        p[6] += seconds * if p[7] == "smoke" { 1.3 } else { 2.0 };
        if p[6] >= 1.0 { continue; }
        p[0] += p[3] * seconds; p[1] += p[4] * seconds; p[2] += p[5] * seconds;
        if p[7] == "dust" || p[7] == "smoke" { p[4] *= 1.0 - 2.0 * seconds; } else { p[4] -= 9.0 * seconds; }
        left.push(p);
    }
    this.puffs = left;
    if this.marks.len() > 0 { let kept = []; for m in this.marks { m[4] -= seconds; if m[4] > 0.0 { kept.push(m); } } this.marks = kept; }
}
fn mark(k, x, z, vx, vz, y) {
    let n = this.marks.len();
    if n > 0 { let m = this.marks[n - 1]; if m[5] == k && distance(m[0], m[2], x, z) < 0.45 { return; } }
    if n >= 46 { this.marks.remove(0); }
    this.marks.push([x, y, z, atan(-vx, -vz), 5.0, k]);
}

/* ---- Drawing ---- */

// (With two players there are buttons at both ends, so the track is a little smaller)
fn view() { if this.people == 2 { camera(0.0, 58.3, 49.5, 0.0, 0.0, 2.3, 14.9); } else if this.people == 0 { camera(0.0, 58.3, 51.4, 0.0, 0.0, 4.2, 15.8); } else { camera(0.0, 58.3, 50.2, 0.0, 0.0, 3.0, 13.9); } }

fn mm(name, map) { map.color = name; map }

// The land and the road, which never change, as one thing
fn make_track() {
    let land = this.land;
    let n = this.path.len();
    solid_block(#{ x: 0, y: -1.1, z: 0, w: 70, h: 2.0, d: 80, color: land.ground, look: land.look });
    for i in 0..n {
        let p = this.path[i]; let q = this.path[(i + 1) % n];
        let before = this.path[(i + n - 1) % n];
        let x = (p[0] + q[0]) / 2.0; let z = (p[2] + q[2]) / 2.0;
        let y = (p[1] + q[1]) / 2.0;
        let turn = atan(-p[3], -p[4]) * 57.29578;
        let climb = q[1] - p[1];
        let kind = p[5];
        // (Both ends are turned halfway to their neighbors, so the pieces meet)
        let a = before[7] * 57.29578; let b = p[7] * 57.29578;
        let deep = if kind == "bridge" { 0.24 } else { max(y, 0.0) + 0.6 };
        // A ramp ends in a wall
        let drop = climb < -0.6;
        let color = switch kind { "mud" => land.mud, "ice" => "ice", "water" => land.bed, "bridge" => land.bridge, _ => land.road };
        let piece = #{ x: x, y: y - deep / 2.0, z: z, w: this.wide * 2.0, h: deep, d: p[6], turn: turn - (b - a) / 4.0, fan: (a + b) / 2.0, rise: climb, color: color, look: if kind == "mud" || kind == "ice" { "jelly" } else if kind == "bridge" { "stone" } else { "rock" } };
        if drop { piece.rise = 0.0; piece.y = q[1] - 0.3; piece.h = 0.6; }
        solid_block(piece);
        if kind == "bridge" && i % 4 == 0 {
            for s in [-1, 1] { let far = this.wide + 0.1; if this.is_clear(p[0] - p[4] * s * far, p[2] + p[3] * s * far, i, 2.3) { solid_can(#{ x: p[0] - p[4] * s * far, y: y / 2.0 - 0.2, z: p[2] + p[3] * s * far, w: 0.3, h: y + 0.3, color: land.bridge, look: "stone" }); } }
        }
        // Bumpers along both edges, higher on the outside of a bend
        for s in [-1, 1] {
            let far = this.wide + 0.16;
            let out = p[7] * s < -0.05;
            let long = p[6] * (1.0 - p[7] * s * far / p[6] * 0.9) + 0.04;
            let tall = if out { 0.62 } else { 0.42 };
            let base = if drop { q[1] } else { y };
            solid_block(#{ x: x - p[4] * s * far, y: base + tall / 2.0 - 0.16, z: z + p[3] * s * far, w: 0.34, h: tall, d: max(long, 0.1), round: 0.12, turn: turn, tilt: if drop { 0.0 } else { atan(climb, p[6]) * 57.29578 }, color: if i / 2 % 2 == 0 { land.rail } else { land.rail2 } });
            // Stacks of tires where a bend is sharpest
            if out && abs(p[7]) > 0.13 && i % 2 == 0 && y < 0.3 && this.is_clear(p[0] - p[4] * s * (far + 0.75), p[2] + p[3] * s * (far + 0.75), i, 2.4) {
                let tx = x - p[4] * s * (far + 0.6); let tz = z + p[3] * s * (far + 0.6);
                for t in 0..2 { solid_can(#{ x: tx, y: 0.1 + t * 0.32, z: tz, w: 0.82, h: 0.3, round: 0.12, color: if t == 1 && i % 4 == 0 { "light" } else { "tire" } }); solid_can(#{ x: tx, y: 0.12 + t * 0.32, z: tz, w: 0.36, h: 0.31, color: "tirehole" }); }
            }
        }
        if kind == "jump" && !drop && (this.path[(i + n - 1) % n][5] != "jump" || i % 2 == 0) {
            for s in [-1, 1] { solid_block(#{ x: x - p[4] * s * 0.42, y: y + 0.02, z: z + p[3] * s * 0.42, w: 0.95, h: 0.05, d: 0.2, turn: turn - s * 32, tilt: atan(climb, p[6]) * 57.29578, color: "light" }); }
        }
        if kind == "mud" && luck(i * 3.0) < 0.8 {
            let s = luck(i * 7.0) * 2.8 - 1.4;
            solid_ball(#{ x: x - p[4] * s, y: y, z: z + p[3] * s, w: 0.4 + luck(i * 2.0) * 0.5, h: 0.16, color: land.mud, look: "jelly" });
        }
    }
    // The line
    let p = this.path[0];
    let turn = atan(-p[3], -p[4]) * 57.29578;
    for a in 0..8 { for b in 0..2 {
        let s = (a - 3.5) * this.wide / 4.0; let f = b * 0.42 - 0.21;
        solid_block(#{ x: p[0] - p[4] * s + p[3] * f, y: p[1] + 0.01, z: p[2] + p[3] * s + p[4] * f, w: this.wide / 4.0, h: 0.04, d: 0.42, turn: turn, color: if (a + b) % 2 == 0 { "light" } else { "ink" } });
    } }
    for s in [-1, 1] {
        let far = this.wide + 0.55;
        let x = p[0] - p[4] * s * far; let z = p[2] + p[3] * s * far;
        solid_can(#{ x: x, y: 1.3, z: z, w: 0.22, h: 2.8, color: "light" });
        solid_ball(#{ x: x, y: 2.8, z: z, size: 0.4, color: land.rail });
    }
    this.scenery(land);
}

// Whether a place is away from every other part of the road
fn is_clear(x, z, own, far) {
    let n = this.path.len();
    for j in 0..n {
        let gap = abs(j - own); gap = min(gap, n - gap);
        if own >= 0 && gap < 5 { continue; }
        let p = this.path[j];
        if distance(p[0], p[2], x, z) < far { return false; }
    }
    true
}

fn scenery(land) {
    let put = 0;
    for k in 0..190 {
        let x = luck(k * 1.7 + this.track * 31) * 40.0 - 20.0;
        let z = luck(k * 2.9 + this.track * 17) * 46.0 - 23.0;
        let inside = abs(x) < 9.2 && abs(z) < 16.0;
        let v = luck(k * 5.3);
        let kind = if v < 0.42 { "tree" } else if v < 0.62 { "rock" } else if v < 0.8 { "bush" } else { "post" };
        let room = if kind == "tree" { 3.5 } else { 3.0 };
        if this.taken(x, z, 1.7) { continue; }
        if !this.is_clear(x, z, -1, room) || put > 74 { continue; }
        if inside && kind == "tree" && !this.is_clear(x, z - 1.5, -1, 3.2) { kind = "bush"; }
        put += 1;
        let big = 0.8 + luck(k * 3.1) * 0.6;
        switch kind {
            "tree" => solid_tree(#{ x: x, y: -0.15, z: z, w: 2.7 * big, h: 3.4 * big, color: if k % 3 == 0 { land.leaves2 } else { land.leaves }, trunk: "wood", seed: k, kind: land.trees }),
            "rock" => { solid_ball(#{ x: x, y: 0.05, z: z, w: 1.3 * big, h: 0.9 * big, d: 1.1 * big, turn: k * 40.0, color: land.rock, look: "rock" }); solid_ball(#{ x: x + 0.7 * big, y: 0.0, z: z + 0.2, w: 0.7 * big, h: 0.5 * big, color: land.rock, look: "rock" }); }
            "bush" => { if land.props == "swamp" && k % 2 == 0 { for a in 0..4 { let r = x + sin(a * 1.9) * 0.3; let t = 0.9 + luck(k + a) * 0.7; solid_can(#{ x: r, y: t / 2.0 - 0.1, z: z + cos(a * 1.9) * 0.3, w: 0.09, h: t, color: "lime" }); solid_can(#{ x: r, y: t, z: z + cos(a * 1.9) * 0.3, w: 0.2, h: 0.45, round: 0.08, color: "mudbrown" }); } continue; } solid_ball(#{ x: x, y: 0.1, z: z, w: 1.1 * big, h: 0.8 * big, d: 1.0 * big, color: land.leaves2, look: "grass" }); }
            _ => { prop(land, k, x, z, big); }
        }
    }
}

// Something that belongs to the land
fn prop(land, k, x, z, big) {
    switch land.props {
        "ruins" => {
            if k % 3 == 0 {
                for s in [-1, 1] { solid_can(#{ x: x + s * 0.8, y: 0.9, z: z, w: 0.5, h: 2.0, top: 0.86, round: 0.04, color: "cream", look: "stone" }); }
                solid_block(#{ x: x, y: 2.05, z: z, w: 2.5, h: 0.36, d: 0.7, round: 0.05, roll: if k % 2 == 0 { 0 } else { 7 }, color: "cream", look: "stone" });
            } else {
                let tall = 0.8 + luck(k * 6.0) * 1.2;
                solid_block(#{ x: x, y: 0.05, z: z, w: 0.95, h: 0.3, d: 0.95, round: 0.05, color: "cream", look: "stone" });
                solid_can(#{ x: x, y: tall / 2.0, z: z, w: 0.62, h: tall, top: 0.9, round: 0.03, color: "cream", look: "stone" });
                solid_can(#{ x: x + 0.95, y: 0.24, z: z + 0.35, w: 0.56, h: 0.9, round: 0.03, turn: k * 37.0, roll: 90, color: "cream", look: "stone" });
            }
        }
        "castle" => {
            if k % 2 == 0 {
                solid_can(#{ x: x, y: 1.0, z: z, w: 1.3, h: 2.2, top: 0.9, color: "coldrock", look: "stone" });
                solid_can(#{ x: x, y: 2.2, z: z, w: 1.45, h: 0.3, color: "coldrock", look: "stone" });
                solid_can(#{ x: x, y: 2.95, z: z, w: 1.5, h: 1.3, top: 0.03, color: "royal" });
                solid_block(#{ x: x, y: 1.3, z: z + 0.6, w: 0.26, h: 0.42, d: 0.12, round: 0.08, color: "lamp", look: "glow" });
            } else {
                solid_ball(#{ x: x, y: 0.4, z: z, size: 1.1 * big, color: "light" }); solid_ball(#{ x: x, y: 0.4 + 0.75 * big, z: z, size: 0.76 * big, color: "light" });
                solid_can(#{ x: x, y: 0.42 + 0.78 * big, z: z + 0.42 * big, w: 0.12, h: 0.4, top: 0.1, tilt: 90, color: "orange" });
                solid_can(#{ x: x, y: 0.4 + 1.2 * big, z: z, w: 0.5 * big, h: 0.4 * big, color: "ink" }); solid_can(#{ x: x, y: 0.4 + 1.04 * big, z: z, w: 0.8 * big, h: 0.07, color: "ink" });
            }
        }
        _ => {
                // Mushrooms as tall as a truck
                solid_can(#{ x: x, y: 0.4, z: z, w: 0.36 * big, h: 1.2 * big, top: 0.7, color: "light" });
                solid_ball(#{ x: x, y: 1.0 * big, z: z, w: 1.25 * big, h: 0.75 * big, color: land.rail });
                for a in 0..4 { solid_ball(#{ x: x + sin(a * 1.7 + k) * 0.34 * big, y: 1.24 * big, z: z + cos(a * 1.7 + k) * 0.34 * big, w: 0.24 * big, h: 0.14 * big, color: "light" }); }
        }
    }
}

fn draw_race() {
    let land = this.land;
    this.view();
    let name = "track " + this.track;
    if model(name) { this.make_track(); end_model(); }
    solid_model(name, #{ });
    for w in this.pools { solid_block(#{ x: w[0], y: -0.32, z: w[1], w: this.wide * 2.0 - 0.02, h: 0.52, d: w[2] - 0.3, turn: w[3] * 57.29578, color: fade(land.water, 0.45), look: "water", flow: this.time * 0.5 }); }
    // (They're up for whoever plays passing somebody or jumping, and at the line)
    let up = this.cheers > 0.0 || this.over > 0.0; for k in 0..this.people { if this.cars[k].up { up = true; } }
    let glad = if up { 1.0 } else { 0.25 };
    for f in this.stands { draw_stand(#{ x: f[0], y: -0.1, z: f[1], turn: f[2], seats: 4, rows: 1, size: 0.95, gap: 0.98, full: 1.0, color: land.rail, key: this.track * 100 + f[3], glad: glad }); }
    if this.fans.len() > 0 { draw_fans(this.fans.map(|f| [f[0], -0.1, f[1], f[2]]), #{ size: 0.95, key: this.track * 100 + 99, glad: glad }); }
    for m in this.marks { let s = sin(m[3]); let c = cos(m[3]); for a in [-0.42, 0.42] { solid_block(#{ x: m[0] + c * a, y: m[1] + 0.015, z: m[2] - s * a, w: 0.17, h: 0.012, d: 0.5, turn: m[3] * 57.29578, color: fade("ink", min(m[4], 1.0) * 0.32) }); } }
    for i in 0..this.coins.len() {
        let c = this.coins[i];
        if c.back > 0.0 { continue; }
        let at = this.road_at(c.i, 0.5, c.side);
        if c.kind == "patch" {
            solid_block(#{ x: at[0], y: at[1] + 0.45, z: at[2], w: 0.62, h: 0.5, d: 0.62, round: 0.14, turn: this.time * 60.0, color: "light" });
            solid_block(#{ x: at[0], y: at[1] + 0.71, z: at[2], w: 0.44, h: 0.05, d: 0.15, turn: this.time * 60.0, color: "heart" }); solid_block(#{ x: at[0], y: at[1] + 0.71, z: at[2], w: 0.15, h: 0.05, d: 0.44, turn: this.time * 60.0, color: "heart" });
        } else { solid_can(#{ x: at[0], y: at[1] + 0.45, z: at[2], w: 0.62, h: 0.14, round: 0.05, turn: this.time * 150.0 + i * 40.0, tilt: 70, color: "gold" }); }
    }
    for d in this.drops {
        let g = min(d.age * 5.0, 1.0);
        if d.kind == "spring" { solid_can(#{ x: d.x, y: d.y + 0.06, z: d.z, w: 0.95 * g, h: 0.12, color: "ink" }); solid_can(#{ x: d.x, y: d.y + 0.2, z: d.z, w: 0.7 * g, h: 0.16, color: "gold" }); solid_can(#{ x: d.x, y: d.y + 0.32, z: d.z, w: 0.85 * g, h: 0.1, round: 0.04, color: "heart" }); }
        else { let color = if d.kind == "sticky" { "sticky" } else { "goo" }; solid_ball(#{ x: d.x, y: d.y, z: d.z, w: 1.5 * g, h: 0.2, d: 1.3 * g, color: color, look: "jelly" }); solid_ball(#{ x: d.x + 0.5, y: d.y, z: d.z + 0.3, w: 0.7 * g, h: 0.18, color: color, look: "jelly" }); solid_ball(#{ x: d.x - 0.5, y: d.y, z: d.z + 0.35, w: 0.5 * g, h: 0.16, color: color, look: "jelly" }); }
    }
    for b in this.blobs { b.x += b.vx * this.lag; b.z += b.vz * this.lag; let turn = atan(-b.vx, -b.vz) * 57.29578; if b.kind == "bubble" { solid_ball(#{ x: b.x, y: b.y, z: b.z, size: 0.75, color: fade("splash", 0.4) }); } else { solid_ball(#{ x: b.x, y: b.y, z: b.z, w: 0.46, h: 0.46, d: 0.8, turn: turn, color: "goo", look: "jelly" }); } }
    for k in 0..this.cars.len() { this.draw_car(k); }
    for p in this.puffs {
        let t = p[6];
        let size = if p[7] == "dust" || p[7] == "smoke" { 0.35 + t * 0.75 } else { 0.3 * (1.0 - t * 0.6) };
        solid_ball(#{ x: p[0], y: p[1], z: p[2], size: size, color: fade(switch p[7] { "dust" => land.dust, "mud" => land.mud, "smoke" => "light", _ => p[7] }, if p[7] == "dust" || p[7] == "smoke" { 0.55 * (1.0 - t) } else { 0.9 }) });
    }
}

fn draw_car(k) {
    let c = this.cars[k];
    let kit = this.kits[k];
    c.x += c.vx * this.lag; c.z += c.vz * this.lag; c.h += c.spin * this.lag; if c.up { c.y += c.vy * this.lag; }
    if c.out > 0.35 { return; }
    let size = if c.out > 0.0 { 1.0 - c.out / 0.35 } else { 1.0 };
    let turn = c.h * 57.29578; let tilt = c.tilt * 57.29578; let roll = c.roll * 57.29578;
    let lift = if c.float { 0.14 + wave(3.0, k) * 0.04 } else { 0.0 };
    let steer = if c.steer > 0.4 { 1 } else if c.steer < -0.4 { -1 } else { 0 };
    let name = car_model(kit.build, steer);
    let y = c.y + lift - c.squash * 0.35;
    solid_model(name, #{ x: c.x, y: y, z: c.z, turn: turn, tilt: tilt, roll: roll, size: size });
    let sit = seat(kit.build);
    let s = sin(c.h); let co = cos(c.h);
    let st = sin(c.tilt);
    let look = kit.look;
    let mood = if c.mood != "" { c.mood } else if c.boost > 0.0 { "joy" } else { look.mood ?? "happy" };
    solid_goo(#{ name: "driver" + k, x: c.x + s * sit[1], y: y + sit[0] * size - st * sit[1], z: c.z + co * sit[1], w: 0.72 * size, h: 0.78 * size, turn: turn + 180, color: look.color, eyes: look.eyes ?? "round", wears: look.wears, mood: mood, loose: 0.6, clear: 0.3 });
    if c.boost > 0.0 {
        for a in [-0.25, 0.25] { let long = 0.9 + sin(this.time * 50.0 + a * 9.0) * 0.25; solid_ball(#{ x: c.x + s * 1.35 + co * a, y: y + 0.42, z: c.z + co * 1.35 - s * a, w: 0.32, h: 0.32, d: long, turn: turn, tilt: tilt, color: fade("flame", 0.85), look: "glow" }); }
    }
    // Which one is yours, at the start and after coming back
    if c.human >= 0 && !this.auto && (this.race < 5.0 || c.safe > 0.0) { solid_can(#{ x: c.x, y: y + 2.15 + wave(5.0, k) * 0.14, z: c.z, w: 0.62, h: 0.62, top: 0.02, tilt: 180, color: if c.human == 0 { "gold" } else { "splash" }, look: "glow" }); }
    if c.bubble > 0.0 || c.safe > 0.0 { solid_ball(#{ x: c.x, y: y + 0.6, z: c.z, size: 2.5 + wave(6.0, k) * 0.08, color: fade(if c.bubble > 0.0 { "splash" } else { "gold" }, 0.22) }); }
}

/* ---- Vehicles. Each part shows. The front is towards -z. ---- */

// Where the driver sits: how high, and how far back
fn seat(b) { let up = height_of(b.drive); switch b.body { "buggy" => [up + 0.24, 0.12], "pickup" => [up + 0.42, 0.0], "van" => [up + 0.66, -0.12], _ => [up + 0.24, 0.02] } }
fn height_of(drive) { switch drive { "big" => 0.52, "tracks" => 0.36, "hover" => 0.34, _ => 0.3 } }

fn car_model(b, steer) {
    if b.drive == "tracks" || b.drive == "hover" { steer = 0; }
    let name = "car " + b.frame + b.body + b.drive + b.engine + b.springs + b.front + b.back + b.color + b.stripe + "," + b.hood + "," + steer;
    if model(name) { make_car(b, steer); end_model(); }
    name
}

fn make_car(b, steer) {
    let up = height_of(b.drive);
    let paint = b.color;
    let dark = mix(paint, "ink", 0.35);
    let wide = switch b.frame { "light" => 0.78, "standard" => 0.9, _ => 1.02 };
    /* Frame */
    if b.frame == "light" {
        for s in [-1, 1] { solid_can(#{ x: s * 0.3, y: up, z: 0, w: 0.12, h: 1.8, tilt: 90, color: "steel" }); }
        for z in [-0.8, 0.0, 0.8] { solid_can(#{ x: 0, y: up, z: z, w: 0.1, h: 0.7, roll: 90, color: "steel" }); }
    } else {
        solid_block(#{ x: 0, y: up, z: 0, w: wide * 0.9, h: 0.16, d: 1.85, round: 0.05, color: "iron" });
        solid_block(#{ x: 0, y: up + 0.03, z: 1.0, w: wide + 0.12, h: 0.16, d: 0.14, round: 0.05, color: "steel" });
        solid_block(#{ x: 0, y: up + 0.03, z: -1.0, w: wide + 0.12, h: 0.16, d: 0.14, round: 0.05, color: "steel" });
        if b.frame == "heavy" {
            for x in [-0.32, 0.0, 0.32] { solid_can(#{ x: x, y: up + 0.22, z: -1.08, w: 0.09, h: 0.5, color: "steel" }); }
            solid_can(#{ x: 0, y: up + 0.44, z: -1.08, w: 0.1, h: 0.95, roll: 90, color: "steel" });
            for s in [-1, 1] { solid_block(#{ x: s * (wide / 2.0 + 0.02), y: up + 0.06, z: 0, w: 0.1, h: 0.24, d: 1.2, round: 0.04, color: "hazard" }); }
        }
    }
    /* Body */
    let top = up + 0.1;
    switch b.body {
        "buggy" => {
            solid_block(#{ x: 0, y: top + 0.1, z: 0.05, w: wide * 0.86, h: 0.24, d: 1.35, round: 0.1, color: paint });
            solid_block(#{ x: 0, y: top + 0.14, z: -0.68, w: wide * 0.66, h: 0.2, d: 0.6, round: 0.09, tilt: -8, color: paint });
            for s in [-1, 1] {
                solid_can(#{ x: s * 0.34, y: top + 0.55, z: 0.5, w: 0.07, h: 0.8, tilt: 10, color: "light" });
                solid_can(#{ x: s * 0.3, y: top + 0.36, z: -0.38, w: 0.06, h: 0.34, tilt: 24, color: "light" });
            }
            solid_can(#{ x: 0, y: top + 0.94, z: 0.43, w: 0.07, h: 0.74, roll: 90, color: "light" });
            stripes(b, 0.0, top + 0.245, -0.68, 0.55, wide * 0.6, -8.0);
        }
        "pickup" => {
            solid_block(#{ x: 0, y: top + 0.18, z: -0.02, w: wide, h: 0.34, d: 1.9, round: 0.1, color: paint });
            solid_block(#{ x: 0, y: top + 0.46, z: 0.0, w: wide * 0.88, h: 0.32, d: 0.62, round: 0.1, color: dark });
            solid_block(#{ x: 0, y: top + 0.47, z: -0.27, w: wide * 0.76, h: 0.24, d: 0.12, round: 0.03, tilt: -18, color: "glass" });
            for s in [-1, 1] { solid_block(#{ x: s * wide * 0.44, y: top + 0.42, z: 0.66, w: 0.09, h: 0.18, d: 0.62, round: 0.03, color: paint }); }
            solid_block(#{ x: 0, y: top + 0.42, z: 0.94, w: wide * 0.95, h: 0.18, d: 0.08, round: 0.03, color: paint });
            solid_block(#{ x: 0, y: top + 0.355, z: 0.63, w: wide * 0.8, h: 0.02, d: 0.58, color: "iron" });
            stripes(b, 0.0, top + 0.355, -0.65, 0.58, wide * 0.8, 0.0);
        }
        "van" => {
            solid_block(#{ x: 0, y: top + 0.42, z: 0.12, w: wide, h: 0.82, d: 1.66, round: 0.14, color: paint });
            solid_block(#{ x: 0, y: top + 0.2, z: -0.78, w: wide * 0.96, h: 0.36, d: 0.44, round: 0.12, color: paint });
            solid_block(#{ x: 0, y: top + 0.56, z: -0.71, w: wide * 0.84, h: 0.34, d: 0.08, round: 0.03, tilt: -12, color: "glass" });
            for s in [-1, 1] { solid_block(#{ x: s * wide * 0.5, y: top + 0.56, z: 0.12, w: 0.03, h: 0.28, d: 1.0, round: 0.02, color: "glass" }); solid_can(#{ x: s * wide * 0.36, y: top + 0.88, z: 0.4, w: 0.05, h: 0.9, tilt: 90, color: "steel" }); }
            stripes(b, 0.0, top + 0.832, 0.35, 1.1, wide * 0.6, 0.0);
        }
        _ => {
            solid_can(#{ x: 0, y: top + 0.14, z: 0, w: wide + 0.12, h: 0.32, d: 1.9, round: 0.14, color: paint });
            solid_can(#{ x: 0, y: top + 0.31, z: 0.02, w: wide * 0.94, h: 0.07, d: 1.2, round: 0.03, color: "light" });
            solid_ball(#{ x: 0, y: top + 0.42, z: 0.02, w: wide * 0.98, h: 1.22, d: 1.2, color: fade("splash", 0.26) });
            stripes(b, 0.0, top + 0.31, -0.74, 0.3, wide * 0.6, 0.0);
        }
    }
    for s in [-1, 1] { solid_ball(#{ x: s * wide * 0.32, y: top + 0.16, z: if b.body == "buggy" { -0.98 } else { -1.0 }, w: 0.2, h: 0.2, d: 0.14, color: "lamp", look: "glow" }); }
    /* What it drives on */
    let wheel = |x, z, size, thick, turn| {
        solid_can(#{ x: x, y: size / 2.0, z: z, w: size, h: thick, round: 0.07, turn: turn, roll: 90, color: "tire" });
        solid_can(#{ x: x, y: size / 2.0, z: z, w: size * 0.52, h: thick + 0.05, round: 0.02, turn: turn, roll: 90, color: "hub" });
        for a in 0..6 { solid_block(#{ x: x, y: size / 2.0 + sin(a * 1.0472) * size * 0.49, z: z + cos(a * 1.0472) * size * 0.49, w: thick * 0.92, h: 0.07, d: 0.1, tilt: a * -60.0 + 90.0, turn: 0, color: "tread" }); }
    };
    switch b.drive {
        "road" => { for s in [-1, 1] { wheel.call(s * 0.58, -0.62, 0.52, 0.27, steer * 24.0); wheel.call(s * 0.6, 0.64, 0.56, 0.32, 0.0); } }
        "big" => { for s in [-1, 1] { wheel.call(s * 0.68, -0.64, 0.92, 0.42, steer * 22.0); wheel.call(s * 0.68, 0.66, 0.96, 0.44, 0.0); solid_can(#{ x: 0, y: 0.46, z: s * 0.65, w: 0.14, h: 1.2, roll: 90, color: "iron" }); } }
        "tracks" => { for s in [-1, 1] {
            solid_block(#{ x: s * 0.62, y: 0.32, z: 0, w: 0.36, h: 0.6, d: 2.0, round: 0.27, color: "tire" });
            for a in 0..8 { solid_block(#{ x: s * 0.62, y: 0.62, z: a * 0.23 - 0.8, w: 0.4, h: 0.06, d: 0.1, color: "steel" }); }
            for z in [-0.64, 0.0, 0.64] { solid_can(#{ x: s * 0.76, y: 0.3, z: z, w: 0.36, h: 0.13, roll: 90, color: "hub" }); }
            solid_block(#{ x: s * 0.62, y: 0.68, z: 0.1, w: 0.42, h: 0.06, d: 1.1, round: 0.03, color: paint });
        } }
        _ => {
            solid_can(#{ x: 0, y: 0.17, z: 0, w: 1.55, h: 0.34, d: 2.3, top: 0.82, round: 0.15, color: "skirt" });
            solid_can(#{ x: 0, y: 0.32, z: 0, w: 1.36, h: 0.06, d: 2.05, round: 0.02, color: "hazard" });
            // Its fan, which pushes it along
            solid_can(#{ x: 0, y: up + 0.62, z: 1.0, w: 0.86, h: 0.2, round: 0.05, tilt: 90, color: "iron" });
            solid_can(#{ x: 0, y: up + 0.62, z: 1.0, w: 0.72, h: 0.22, tilt: 90, color: "tirehole" });
            for a in 0..3 { solid_block(#{ x: 0, y: up + 0.62, z: 1.05, w: 0.68, h: 0.1, d: 0.2, roll: a * 60, color: "light" }); }
        }
    }
    /* Springs */
    if b.drive != "hover" {
        let coil = switch b.springs { "soft" => "sky", "stiff" => "heart", _ => "gold" };
        for s in [-1, 1] { for z in [-0.62, 0.64] { for a in 0..3 { solid_can(#{ x: s * 0.4, y: up + 0.04 + a * 0.1, z: z, w: if b.springs == "stiff" { 0.17 } else { 0.2 }, h: 0.055, round: 0.02, color: coil }); } } }
    }
    /* Engine, at the back */
    let back = switch b.body { "pickup" => [top + 0.44, 0.62], "van" => [top + 0.3, 1.0], "buggy" => [top + 0.32, 0.72], _ => [top + 0.36, 0.78] };
    let big = switch b.engine { "small" => 0.7, "medium" => 0.9, _ => 1.12 };
    solid_block(#{ x: 0, y: back[0], z: back[1], w: 0.46 * big, h: 0.28 * big, d: 0.36 * big, round: 0.04, color: "steel" });
    solid_block(#{ x: 0, y: back[0] + 0.15 * big, z: back[1], w: 0.3 * big, h: 0.1, d: 0.26 * big, round: 0.03, color: if b.engine == "large" { "heart" } else { "iron" } });
    let pipes = switch b.engine { "small" => [0.2], "medium" => [-0.26, 0.26], _ => [-0.4, -0.24, 0.24, 0.4] };
    for x in pipes { solid_can(#{ x: x, y: back[0] + 0.12, z: back[1] + 0.2, w: 0.1, h: 0.46 * big, tilt: 38, color: "chrome" }); }
    if b.engine == "large" { solid_can(#{ x: 0, y: back[0] + 0.3, z: back[1], w: 0.26, h: 0.18, top: 1.3, color: "chrome" }); }
    /* Weapons */
    let roof = switch b.body { "van" => [top + 0.93, -0.3], "pickup" => [top + 0.42, -0.7], "buggy" => [top + 0.36, -0.72], _ => [top + 0.4, -0.82] };
    let tubes = if b.front == "double" { [-0.14, 0.14] } else { [0.0] };
    let fat = if b.front == "bubble" { 0.26 } else { 0.17 };
    solid_ball(#{ x: 0, y: roof[0], z: roof[1] + 0.12, w: 0.3, h: 0.26, d: 0.3, color: if b.front == "bubble" { "splash" } else { "goo" }, look: "jelly" });
    for x in tubes { solid_can(#{ x: x, y: roof[0] + 0.05, z: roof[1] - 0.18, w: fat, h: 0.5, top: if b.front == "bubble" { 0.6 } else { 0.85 }, tilt: 90, color: "iron" }); solid_can(#{ x: x, y: roof[0] + 0.05, z: roof[1] - 0.42, w: fat + 0.05, h: 0.08, tilt: 90, color: if b.front == "bouncy" { "gold" } else { "chrome" } }); }
    let tail = switch b.back { "spring" => "gold", "sticky" => "sticky", _ => "goo" };
    for s in [-1, 1] { solid_can(#{ x: s * wide * 0.32, y: up + 0.2, z: 1.08, w: 0.24, h: 0.32, round: 0.06, roll: 90, color: tail }); }
    solid_can(#{ x: 0, y: up + 0.12, z: 1.14, w: 0.16, h: 0.24, top: 1.4, tilt: -120, color: "iron" });
    /* A goo on the hood */
    if b.hood > 0 { let g = content("hoods")[b.hood]; solid_goo(#{ x: 0, y: roof[0] + if b.body == "van" { -0.45 } else { 0.1 }, z: -0.98, size: 0.32, turn: 180, color: g.color, wears: g.wears, mood: "joy", clear: 0.2 }); }
}

fn stripes(b, x, y, z, long, wide, tilt) {
    if b.stripe == 0 { return; }
    let places = switch b.stripe { 1 => [0.0], 2 => [-0.22, 0.22], _ => [-0.32, 0.0, 0.32] };
    for p in places { solid_block(#{ x: x + p * wide, y: y + 0.008, z: z, w: wide * (if b.stripe == 1 { 0.3 } else { 0.18 }), h: 0.02, d: long, tilt: tilt, color: "light" }); }
}

/* ---- After a race ---- */

fn noise(name) { if this.screen == "race" { sound(name); } }

// Whoever leaves after the finish line keeps the win and the prize
fn leave_race() { if this.people > 0 && this.over > 0.0 { this.end_race(); } else { this.show_track(this.track); } }

fn prize(place) { ([300, 200, 140, 90][place - 1] * (1.0 + (this.track - 1) * 0.14 + (this.season - 1) * 0.4) / 10.0).round().to_int() * 10 }

fn end_race() {
    this.screen = "end";
    this.pay = [];
    let best = 9;
    for p in 0..this.people {
        let place = this.cars[p].place;
        best = min(best, place);
        let won = this.prize(place);
        this.pay.push(#{ place: place, prize: won, found: this.cars[p].got });
        this.shops[p].coins += won + this.cars[p].got;
    }
    // (Racing only each other, nobody can come 3rd, so a finish is worth one star)
    this.stars_now = if this.cars.len() < 4 { 1 } else { 4 - best };
    while this.stars.len() < this.track { this.stars.push(0); }
    this.stars[this.track - 1] = max(this.stars[this.track - 1], this.stars_now);
    let all = this.rails.len();
    if this.stars_now > 0 {
        this.tries = 0;
        if this.reached == this.track {
            this.reached += 1;
            this.tell("won" + this.track);
            if this.track == all { sound("cup"); }
        }
    } else { this.tries += 1; }
}
fn next_open() { this.reached > this.track }

fn end_buttons() {
    let all = this.rails.len();
    let first = if this.stars_now == 0 { ["again", "Race again"] } else if this.track >= all { if this.reached > all { ["season", "Next season"] } else { ["again", "Race again"] } } else { ["next", "Next race"] };
    if first[0] == "again" { [first, ["garage", "Garage"], ["map", "Tracks"]] } else { [first, ["garage", "Garage"], ["again", "Again"]] }
}

// All the races again, against better rivals. The garages, and the stars, stay
fn new_season() { this.season += 1; this.reached = 1; this.tries = 0; this.told = ["start"]; this.show_track(1); this.tell("season"); }

/* ---- The garage ---- */

fn slots() { [["set", "Builds"], ["frame", "Frame"], ["body", "Body"], ["drive", "Drive"], ["engine", "Engine"], ["springs", "Springs"], ["front", "Front"], ["back", "Back"], ["paint", "Paint"]] }

fn say_note(words) { this.note = words; this.noted = 3.0; }

fn has_part(id) { this.shops[this.who].own.contains(id) }
// What a ready-made set still costs: only the parts you don't have
fn set_price(one) { let sum = 0; for slot in ["frame", "body", "drive", "engine", "springs", "front", "back"] { let p = part_of(slot, one.build[slot]); if !this.has_part(slot + p.id) { sum += p.price; } } sum }
fn is_fitted(one) { for slot in one.build.keys() { if this.shops[this.who].build[slot] != one.build[slot] { return false; } } true }

// What the garage's cards offer now: [id, name, price or 0, on it, have it, build, says]
fn offers() {
    let slot = slots()[this.tab][0];
    let shop = this.shops[this.who];
    let all = [];
    if slot == "paint" { return all; }
    if slot == "set" {
        for one in content("sets") {
            let build = shop.build;
            for key in one.build.keys() { build[key] = one.build[key]; }
            all.push([one.id, one.name, this.set_price(one), this.is_fitted(one), this.set_price(one) == 0, build, one.says]);
        }
        return all;
    }
    for p in content("parts")[slot] {
        let build = shop.build; build[slot] = p.id;
        let have = this.has_part(slot + p.id);
        all.push([p.id, p.name, if have { 0 } else { p.price }, shop.build[slot] == p.id, have, build, p.says]);
    }
    all
}

fn choose(n) {
    let o = this.some[n];
    let short_of = o[2] - this.shops[this.who].coins;
    if short_of > 0 { sound("no"); this.say_note("You need " + short_of + if short_of == 1 { " more coin for that." } else { " more coins for that." }); return; }
    this.shops[this.who].coins -= o[2];
    for slot in ["frame", "body", "drive", "engine", "springs", "front", "back"] { let id = slot + o[5][slot]; if !this.has_part(id) { this.shops[this.who].own.push(id); } }
    this.shops[this.who].build = o[5];
    sound(if o[2] > 0 { "buy" } else { "tap" });
    this.say_note(o[6]);
    this.some = this.offers();
    this.bars = marks_of(this.shops[this.who].build);
}

// How good a build is, from 0 to 1: speed, pickup, grip, armor, and weight
fn marks_of(build) {
    let k = kit_of(build, 0, "", #{});
    [["Speed", (k.top - 6.4) / 3.2], ["Pickup", (k.pull - 4.0) / 8.5], ["Grip", (k.grip - 1.4) / 7.0], ["Armor", k.most / 5.0], ["Weight", k.weight / 2.2]]
}

/* ---- Pressing things ---- */

fn row(ids, x, y, w, h, gap) { let all = []; let i = 0; for id in ids { all.push(#{ id: id[0], label: id[1], x: x + i * (w + gap), y: y, w: w, h: h }); i += 1; } all }

fn map_buttons() {
    let all = [];
    let n = this.rails.len();
    for i in 0..n { if i < this.reached { all.push(#{ id: "track" + (i + 1), label: "Race " + (i + 1) + ", " + this.rails[i][1], x: 0.045 + i * 0.1155, y: 1.215, w: 0.105, h: 0.12 }); } }
    all += row([["one", "One player"], ["two", "Two players"], ["gas", if this.own_gas { "You press the gas" } else { "The gas presses itself" }]], 0.05, 1.355, 0.205, 0.085, 0.012);
    if this.players == 2 { all.push(#{ id: "rivals", label: if this.rivals_on { "Rivals race too" } else { "Just us two" }, x: 0.701, y: 1.355, w: 0.249, h: 0.085 }); }
    all.push(#{ id: "garage", label: "Garage", x: 0.05, y: 1.46, w: 0.36, h: 0.115 });
    all.push(#{ id: "race", label: "Race!", x: 0.43, y: 1.46, w: 0.52, h: 0.115 });
    all
}

fn garage_buttons() {
    let all = [];
    let names = slots();
    for i in 0..9 { let high = i / 5; all.push(#{ id: "slot" + i, label: names[i][1], x: if high == 0 { 0.03 + i * 0.189 } else { 0.03 + (i - 5) * 0.237 }, y: 0.875 + high * 0.082, w: if high == 0 { 0.182 } else { 0.229 }, h: 0.074 }); }
    if names[this.tab][0] == "paint" {
        let colors = content("paints");
        for i in 0..colors.len() { all.push(#{ id: "color" + i, label: "Paint it " + colors[i], x: 0.04 + i * 0.0925, y: 1.055, w: 0.085, h: 0.1 }); }
        for i in 0..4 { all.push(#{ id: "stripe" + i, label: ["No stripes", "One stripe", "Two stripes", "Three stripes"][i], x: 0.04 + i * 0.232, y: 1.17, w: 0.222, h: 0.11 }); }
        for i in 0..content("hoods").len() { all.push(#{ id: "hood" + i, label: if i == 0 { "Nobody on the hood" } else { "Goo " + i + " on the hood" }, x: 0.04 + i * 0.1855, y: 1.295, w: 0.1755, h: 0.125 }); }
    } else {
        let some = this.some;
        let n = some.len(); let w = (0.94 - (n - 1) * 0.015) / n;
        for i in 0..n { let o = some[i]; all.push(#{ id: "part" + i, label: o[1] + if o[3] { ", on it" } else if o[4] { ", yours" } else { ", " + counted(o[2], "coin") }, x: 0.03 + i * (w + 0.015), y: 1.05, w: w, h: 0.31 }); }
    }
    if this.players == 2 { all += row([["who0", "Player 1's garage"], ["who1", "Player 2's garage"]], 0.03, 0.135, 0.2, 0.08, 0.012); }
    all.push(#{ id: "map", label: "Back to the tracks", x: 0.03, y: 1.465, w: 0.36, h: 0.11 });
    all.push(#{ id: "race", label: "Race!", x: 0.41, y: 1.465, w: 0.56, h: 0.11 });
    all
}

// Each player's five buttons. The second player's are at the far end, turned around
fn race_buttons() {
    let all = [];
    for p in 0..this.people {
        let i = 0;
        for one in [["left", "Steer left", 0.02, 0.18], ["right", "Steer right", 0.21, 0.18], ["fire", "Fire", 0.45, 0.17], ["drop", "Drop", 0.63, 0.17], ["boost", "Boost", 0.81, 0.17]] {
            let b = #{ id: one[0] + p, label: one[1], x: one[2], y: 1.385, w: one[3], h: 0.2, hold: true };
            // (Room between them for each one's place and lap)
            if this.people == 2 { b.w = 0.148; b.x = [0.015, 0.171, 0.525, 0.681, 0.837][i]; b.h = 0.165; b.y = 1.42; i += 1; }
            if p == 1 { b.x = 1.0 - b.x - b.w; b.y = 1.6 - b.y - b.h; }
            all.push(b);
        }
        if this.own_gas { let b = #{ id: "gas" + p, label: "Gas", x: 0.81, y: 1.155, w: 0.17, h: 0.2, hold: true }; if this.people == 2 { b.w = 0.148; b.x = 0.837; b.h = 0.15; b.y = 1.255; } if p == 1 { b.x = 1.0 - b.x - b.w; b.y = 1.6 - b.y - b.h; } all.push(b); }
    }
    if this.people == 2 { all.push(#{ id: "leave", label: "Leave the race", x: 0.9, y: 0.75, w: 0.09, h: 0.09 }); } else { all.push(#{ id: "leave", label: "Leave the race", x: 0.89, y: 0.02, w: 0.09, h: 0.09 }); }
    all
}

fn spots() {
    if this.made != content("made") { this.catch_up(); }
    if this.talking() { return talk_spots(); }
    switch this.screen { "map" => this.map_buttons(), "garage" => this.garage_buttons(), "end" => card_spots(this.end_buttons()), _ => this.race_buttons() }
}

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    if this.screen == "race" {
        if id == "leave" { sound("tap"); this.leave_race(); return true; }
        let p = if id.ends_with("1") { 1 } else { 0 };
        let k = ["fire", "drop", "boost"].index_of(id.sub_string(0, id.len() - 1));
        if k >= 0 { this.note_tap(p, k); }
        return true;
    }
    if id.starts_with("part") { this.choose(parse_int(id.sub_string(4))); return true; }
    sound("tap");
    this.noted = 0.0;
    let shop = this.who;
    if id.starts_with("track") { this.show_track(parse_int(id.sub_string(5))); }
    else if id.starts_with("slot") { this.tab = parse_int(id.sub_string(4)); }
    else if id.starts_with("color") { this.shops[shop].build.color = content("paints")[parse_int(id.sub_string(5))]; }
    else if id.starts_with("stripe") { this.shops[shop].build.stripe = parse_int(id.sub_string(6)); }
    else if id.starts_with("hood") { this.shops[shop].build.hood = parse_int(id.sub_string(4)); }
    else if id.starts_with("who") { this.who = parse_int(id.sub_string(3)); }
    else {
        switch id {
            "one" => { this.players = 1; this.who = 0; }
            "two" => { this.players = 2; }
            "rivals" => { this.rivals_on = !this.rivals_on; }
            "gas" => { this.own_gas = !this.own_gas; }
            "garage" => { this.screen = "garage"; this.people = 0; this.tell("garage"); }
            "map" => { this.show_track(this.track); }
            "race" | "again" => { this.begin_race(); }
            "next" => { this.track += 1; this.begin_race(); }
            "season" => { this.new_season(); }
            _ => { return false; }
        }
    }
    if this.screen == "garage" { this.some = this.offers(); this.bars = marks_of(this.shops[this.who].build); }
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.screen == "race" { if key == "Escape" || key == "Backspace" { this.leave_race(); } else { this.race_key(key); } return true; }
    // B, or Backspace, goes back
    if (key == "." || key == "2:." || key == "Backspace") && this.screen != "map" { this.show_track(this.track); return true; }
    false
}

fn finished() { false }
fn status() {
    if this.screen == "race" && this.people == 1 { let c = this.cars[0]; return "Lap " + limit(c.laps + 1, 1, this.laps) + " of " + this.laps + ". " + nth(c.place) + " of " + this.cars.len() + "."; }
    if this.screen == "garage" { "Garage. " + counted(this.shops[this.who].coins, "coin") } else { this.named + ", " + this.land.name }
}

/* ---- Drawing the screens ---- */

fn draw() {
    if this.screen == "garage" { this.draw_garage(); } else { this.draw_race(); }
    if this.screen != "garage" { this.weather(); }
    if this.talking() { if this.screen == "garage" { plain_rect(-1.6, -0.5, 4.2, 2.6, 0.0, "#1d1538b0"); } this.draw_talk(); return; }
    switch this.screen { "map" => this.draw_map(), "garage" => (), "end" => this.draw_end(), _ => this.draw_hud() }
}

fn weather() {
    let kind = this.land.weather;
    if kind == "" { return; }
    for i in 0..22 {
        let a = luck(i * 3.3); let b = luck(i * 7.7);
        switch kind {
            "snow" => { let y = (b * 1.6 + this.time * (0.09 + a * 0.08)) % 1.64 - 0.02; let size = 0.007 + b * 0.009; plain_oval((a + sin(this.time * 0.7 + i) * 0.03) % 1.0, y, size, size, "#ffffffd0"); }
            "rain" => { let y = (b * 1.6 + this.time * (1.3 + a * 0.5)) % 1.7 - 0.08; let x = (a * 1.2 - y * 0.12 + 0.1) % 1.1; line(x, y, x - 0.007, y + 0.055, 0.0032, "#d9f0ff80"); }
            _ => { let x = (a + this.time * (0.35 + b * 0.3)) % 1.3 - 0.2; let y = b * 1.6; line(x, y, x + 0.08, y + 0.004, 0.0035, "#fff3d060"); }
        }
    }
}

fn chip(b, words, on, color) { rect(b.x, b.y, b.w, b.h, min(b.h * 0.4, 0.035), if on { color } else { paint("shade") }); text(words, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(words, b.w - 0.03, min(b.h * 0.5, 0.046)), paint("light")); }

fn draw_map() {
    rect(0.14, 0.025, 0.72, 0.135, 0.05, paint("shade"));
    text(this.named, 0.5, 0.072, fits(this.named, 0.66, 0.062), paint("light"));
    text(this.land.name + ", season " + this.season, 0.5, 0.127, 0.036, paint("star"));
    rect(0.02, 1.19, 0.96, 0.4, 0.05, paint("shade"));
    let n = this.rails.len();
    let spots = this.map_buttons();
    for i in 0..n {
        let x = 0.045 + i * 0.1155; let y = 1.215;
        let open = i < this.reached;
        if i + 1 == this.track { rect(x - 0.006, y - 0.006, 0.117, 0.132, 0.034, paint("star")); }
        rect(x, y, 0.105, 0.12, 0.03, if open { this.rails[i][0] } else { paint("off") });
        if open {
            text("" + (i + 1), x + 0.052, y + 0.045, 0.06, paint("light"));
            for k in 0..3 { sign("star", x + 0.013 + k * 0.027, y + 0.082, 0.026, 0.026, if i < this.stars.len() && this.stars[i] > k { paint("star") } else { "#00000055" }); }
        } else { lock(x + 0.052, y + 0.06, 0.05); }
    }
    for b in spots {
        switch b.id {
            "one" => chip(b, if this.players == 2 { "1 player" } else { "1 player" }, this.players == 1, paint("button")),
            "two" => chip(b, "2 players", this.players == 2, paint("button")),
            "gas" => chip(b, if this.own_gas { "Own gas" } else { "Auto gas" }, !this.own_gas, paint("button")),
            "rivals" => chip(b, if this.rivals_on { "Rivals too" } else { "Just us" }, this.rivals_on, paint("button")),
            "garage" => draw_button(b, "Garage", "violet", true),
            "race" => draw_button(b, "Race!", paint("good"), true),
            _ => ()
        }
    }
    if this.players == 1 { let c = this.shops[0].coins; badge("sun", paint("star"), short(c), 0.701, 1.355, 0.249); }
}
fn lock(x, y, size) { plain_rect(x - size * 0.36, y - size * 0.05, size * 0.72, size * 0.5, size * 0.1, paint("light")); frame(x - size * 0.24, y - size * 0.45, size * 0.48, size * 0.62, size * 0.22, size * 0.11, paint("light")); }

fn draw_end() {
    let one = this.pay[0];
    let buttons = this.end_buttons();
    let title = ""; let says = "";
    if this.people == 1 {
        title = if one.place == 1 { if demo() { "Blue wins!" } else { "You won!" } } else { (if demo() { "Blue" } else { "You" }) + " came " + nth(one.place) };
        says = if one.found > 0 { "Prize " + one.prize + " + " + one.found + " found = " + counted((one.prize + one.found), "coin") } else { "Prize: " + counted(one.prize, "coin") };
    } else {
        let two = this.pay[1];
        title = if one.place < two.place { "Player 1 wins!" } else { "Player 2 wins!" };
        says = "Player 1: " + nth(one.place) + ", " + (one.prize + one.found) + ". Player 2: " + nth(two.place) + ", " + (two.prize + two.found) + ".";
    }
    let winner = if this.people == 2 && this.pay[1].place < one.place { 1 } else { 0 };
    draw_card(#{ title: title, good: this.stars_now > 0, stars: this.stars_now, says: says, goo: this.kits[winner].look.color, mood: if this.stars_now == 3 { "joy" } else if this.stars_now > 0 { "happy" } else { "dizzy" } }, buttons);
    if this.stars_now == 0 { let y = card_top() + 0.75; rect(0.1, y, 0.8, 0.09, 0.045, paint("shade")); text("Come 3rd or better for the next race.", 0.5, y + 0.046, 0.041, paint("light")); }
}

fn draw_hud() {
    if this.people == 1 {
        let c = this.cars[0];
        rect(0.02, 0.02, 0.2, 0.125, 0.04, paint("shade"));
        text(nth(c.place), 0.12, 0.085, 0.09, if c.place == 1 { paint("star") } else { paint("light") });
        badge("Lap " + limit(c.laps + 1, 1, this.laps) + "/" + this.laps, 0.24, 0.02, 0.24);
        badge("sun", paint("star"), "" + c.got, 0.5, 0.02, 0.2);
        for k in 0..c.most { sign("heart", 0.245 + k * 0.052, 0.112, 0.047, 0.045, if k < c.hp { "heart" } else { "#00000066" }); }
    } else {
        for p in 0..2 {
            let c = this.cars[p];
            let y = if p == 0 { 1.42 } else { 0.015 };
            let x = if p == 0 { 0.422 } else { 0.578 };
            rect(x - 0.095, y, 0.19, 0.165, 0.045, paint("shade"));
            text(nth(c.place), x, y + 0.06, 0.07, if c.place == 1 { paint("star") } else { paint("light") });
            text("Lap " + limit(c.laps + 1, 1, this.laps) + "/" + this.laps, x, y + 0.125, 0.037, paint("light"));
        }
    }
    // Who's who, over their vehicles
    this.view();
    for p in 0..this.people {
        let c = this.cars[p];
        if c.out > 0.35 { continue; }
        let at = on_screen(c.x, c.y + 1.7, c.z);
        if at == () { continue; }
        let y = at.y - 0.02 + wave(4.0, p) * 0.006;
        if this.people == 2 { plain_oval(at.x - 0.026, y - 0.05, 0.052, 0.052, "ink"); plain_oval(at.x - 0.021, y - 0.045, 0.042, 0.042, this.kits[p].build.color); text("" + (p + 1), at.x, y - 0.023, 0.038, "light"); for k in 0..c.most { plain_rect(at.x - c.most * 0.008 + k * 0.016, y + 0.006, 0.013, 0.009, 0.003, if k < c.hp { "heart" } else { "#00000088" }); } }
        else if this.race < 6.0 || c.safe > 0.0 { sign("arrow", at.x - 0.028, y - 0.045, 0.056, 0.05, "gold", 90); }
    }
    for b in this.race_buttons() {
        if b.id == "leave" { rect(b.x, b.y, b.w, b.h, 0.03, paint("shade")); sign("cross", b.x + 0.022, b.y + 0.022, 0.046, 0.046, paint("light")); continue; }
        let p = if b.id.ends_with("1") { 1 } else { 0 };
        let what = b.id.sub_string(0, b.id.len() - 1);
        let on = pressing(b.id);
        let k = ["fire", "drop", "boost"].index_of(what);
        let left = if k >= 0 { this.cars[p].shots[k] } else { 1 };
        let flip = p == 1;
        let y = b.y + if on { 0.006 } else { 0.0 };
        rect(b.x, y, b.w, b.h, 0.05, switch what { "fire" => fade("heart", if left > 0 { 0.88 } else { 0.35 }), "drop" => fade("violet", if left > 0 { 0.88 } else { 0.35 }), "boost" => fade("flame", if left > 0 { 0.92 } else { 0.35 }), "gas" => fade("good", if on { 1.0 } else { 0.85 }), _ => if on { "#ffffffb0" } else { "#1d1538a0" } });
        let mid = b.x + b.w / 2.0; let up = if flip { y + b.h - 0.078 } else { y + 0.078 };
        let turn = if flip { 180 } else { 0 };
        let light = if left > 0 { paint("light") } else { "#ffffff80" };
        switch what {
            "left" => sign("arrow", mid - 0.05, y + b.h / 2.0 - 0.05, 0.1, 0.1, light, 180 + turn),
            "right" => sign("arrow", mid - 0.05, y + b.h / 2.0 - 0.05, 0.1, 0.1, light, turn),
            "fire" => { for a in 0..3 { plain_oval(mid - 0.018 + (if flip { -1 } else { 1 }) * (a - 1) * 0.036 - a * 0.004, up - 0.018 - a * 0.004, 0.036 + a * 0.008, 0.036 + a * 0.008, light); } }
            "gas" => sign("arrow", mid - 0.05, y + b.h / 2.0 - 0.05, 0.1, 0.1, light, 270 + turn),
            "drop" => sign("drop", mid - 0.04, up - 0.042, 0.08, 0.084, light, turn),
            _ => sign("bolt", mid - 0.042, up - 0.045, 0.084, 0.09, light, turn)
        }
        if k >= 0 {
            let full = this.kits[p].shots[k];
            let dy = if flip { y + 0.026 } else { y + b.h - 0.044 };
            for a in 0..full { plain_oval(mid - full * 0.0115 + a * 0.023 + 0.002, dy, 0.018, 0.018, if a < left { paint("light") } else { "#00000055" }); }
        }
    }
    if this.wait > 0.0 {
        let left = this.wait.ceiling().to_int();
        if left > 0 && left < 4 { text("" + left, 0.5, 0.75, 0.32, paint("light")); }
    } else if this.race < 0.9 { text("Go!", 0.5, 0.75, 0.3, paint("star")); }
}

/* ---- The garage, where the cards show your own vehicle with each part on it ---- */

fn garage_view() { camera_flat(0.0, 9.0, 18.0, 0.0, 0.0, 0.0, 10.0); }
// A place seen at x, y on the screen, `near` in front of the wall
fn at_view(x, y, near) {
    // (The way up on the screen, and the way to the camera, whose slope is 9 up in 18)
    let up = (0.8 - y) * 10.0;
    [(x - 0.5) * 10.0, up * 0.8944 + near * 0.4472, -up * 0.4472 + near * 0.8944]
}

fn draw_garage() {
    this.garage_view();
    let shop = this.shops[this.who];
    let build = shop.build;
    if model("garage") {
        let wall = at_view(0.5, 0.8, -9.0);
        solid_block(#{ x: 0, y: wall[1], z: wall[2], w: 44, h: 44, d: 1, tilt: -26.565, color: "wall" });
        // The shelf the cards stand on
        let low = at_view(0.5, 1.4, 4.0);
        solid_block(#{ x: 0, y: low[1], z: low[2], w: 40, h: 11.3, d: 1, round: 0.2, tilt: -26.565, color: "bench" });
        // A turntable
        let t = at_view(0.5, 0.66, -1.0);
        solid_can(#{ x: 0, y: t[1] - 0.42, z: t[2], w: 7.4, h: 0.6, round: 0.12, color: "hazard" });
        solid_can(#{ x: 0, y: t[1] - 0.2, z: t[2], w: 6.9, h: 0.4, round: 0.1, color: "iron" });
        for a in 0..14 { solid_block(#{ x: sin(a * 0.4488) * 3.62, y: t[1] - 0.42, z: t[2] + cos(a * 0.4488) * 3.62, w: 0.7, h: 0.4, d: 0.18, turn: a * 25.714, color: "ink" }); }
        solid_block(#{ x: 0, y: t[1] - 3.7, z: t[2] - 5.0, w: 40, h: 6, d: 17, color: "floor", look: "road" });
        // Tires, drums, and lamps
        for s in [-1, 1] {
            for k in 0..4 { solid_can(#{ x: s * 4.25, y: t[1] - 0.5 + k * 0.46, z: t[2] - 3.4, w: 1.5, h: 0.44, round: 0.17, color: if k == 2 { "light" } else { "tire" } }); }
            solid_can(#{ x: s * 5.8, y: t[1] + 0.2, z: t[2] - 3.0, w: 1.3, h: 1.9, round: 0.08, color: if s < 0 { "heart" } else { "goo" } });
            solid_can(#{ x: s * 2.6, y: t[1] + 6.2, z: t[2] - 3.5, w: 1.3, h: 0.7, top: 0.3, color: "iron" });
            solid_ball(#{ x: s * 2.6, y: t[1] + 5.85, z: t[2] - 3.5, w: 0.8, h: 0.4, color: "lamp", look: "glow" });
        }
        // Flags on a line
        for i in 0..15 { let a = i - 7; solid_can(#{ x: a * 0.78, y: t[1] + 4.2 + a * a * 0.018, z: t[2] - 5.0, w: 0.5, h: 0.62, d: 0.06, top: 0.04, roll: 180, color: ["heart", "gold", "sky", "goo"][i % 4] }); }
        end_model();
    }
    solid_model("garage", #{ });
    let t = at_view(0.5, 0.66, -1.0);
    let turn = this.time * 26.0 + 215.0;
    let bob = changed("fit", "" + this.who + car_model(build, 0));
    solid_model(car_model(build, 0), #{ x: t[0], y: t[1] + bob * 0.5, z: t[2], turn: turn, size: 2.55 });
    let sit = seat(build);
    let a = turn / 57.29578;
    let look = content("drivers")[this.who];
    solid_goo(#{ name: "owner" + this.who, x: t[0] + sin(a) * sit[1] * 2.55, y: t[1] + bob * 0.5 + sit[0] * 2.55, z: t[2] + cos(a) * sit[1] * 2.55, w: 1.84, h: 1.98, turn: turn + 180, color: look.color, eyes: look.eyes ?? "round", wears: look.wears, mood: if bob > 0.05 { "joy" } else { "happy" }, clear: 0.3 });

    let names = slots();
    let slot = names[this.tab][0];
    let spots = this.garage_buttons();
    let some = this.some;
    for b in spots {
        if !b.id.starts_with("part") { continue; }
        let o = some[parse_int(b.id.sub_string(4))];
        let m = at_view(b.x + b.w / 2.0, b.y + b.h / 2.0, 5.0);
        solid_block(#{ x: m[0], y: m[1], z: m[2], w: b.w * 10.0, h: b.h * 10.0, d: 0.5, round: 0.22, tilt: -26.565, color: if o[3] { "good" } else { "shelf" } });
        let c = at_view(b.x + b.w / 2.0, b.y + 0.165, 7.0);
        let turn = switch slot { "engine" | "back" => 28.0, "front" => 212.0, _ => 222.0 };
        solid_model(car_model(o[5], 0), #{ x: c[0], y: c[1], z: c[2], turn: turn, size: min(b.w * 4.4, 1.05) });
    }

    /* Over it */
    badge("sun", paint("star"), "" + shop.coins, 0.68, 0.03, 0.29);
    text_left(if this.players == 2 { "Player " + (this.who + 1) } else { "Garage" }, 0.04, 0.075, 0.07, paint("light"));
    let was = this.bars;
    let i = 0;
    for m in was {
        let y = (if this.players == 2 { 0.25 } else { 0.14 }) + i * 0.045;
        text_left(m[0], 0.04, y + 0.012, 0.034, paint("light"));
        plain_rect(0.18, y, 0.15, 0.022, 0.011, "#00000066");
        plain_rect(0.18, y, 0.15 * limit(glide("mark" + i, m[1]), 0.07, 1.0), 0.022, 0.011, paint("star"));
        i += 1;
    }
    for b in spots {
        let id = b.id;
        if id.starts_with("slot") { chip(b, b.label, id == "slot" + this.tab, paint("button")); }
        else if id.starts_with("who") { chip(b, "Player " + (parse_int(id.sub_string(3)) + 1), id == "who" + this.who, paint("button")); }
        else if id.starts_with("part") {
            let o = some[parse_int(id.sub_string(4))];
            text(o[1], b.x + b.w / 2.0, b.y + 0.225, fits(o[1], b.w - 0.02, 0.042), paint("light"));
            if o[3] { sign("check", b.x + b.w / 2.0 - 0.026, b.y + 0.248, 0.052, 0.05, paint("light")); }
            else if o[4] { text(if demo() { "Blue's" } else { "Yours" }, b.x + b.w / 2.0, b.y + 0.272, 0.037, paint("light")); }
            else { let on = o[2] <= shop.coins; rect(b.x + 0.012, b.y + 0.247, b.w - 0.024, 0.052, 0.024, if on { paint("good") } else { paint("off") }); text("" + o[2], b.x + b.w / 2.0 + 0.018, b.y + 0.274, 0.038, paint("light")); sign("sun", b.x + b.w / 2.0 - 0.055, b.y + 0.257, 0.033, 0.033, paint("star")); }
        }
        else if id.starts_with("color") { let c = content("paints")[parse_int(id.sub_string(5))]; if build.color == c { rect(b.x - 0.004, b.y - 0.004, b.w + 0.008, b.h + 0.008, 0.03, paint("light")); } rect(b.x + 0.004, b.y + 0.004, b.w - 0.008, b.h - 0.008, 0.025, c); if build.color == c { sign("check", b.x + 0.022, b.y + 0.03, 0.042, 0.042, paint("light")); } }
        else if id.starts_with("stripe") { let n = parse_int(id.sub_string(6)); rect(b.x, b.y, b.w, b.h, 0.03, if build.stripe == n { paint("good") } else { paint("shade") }); let x = b.x + b.w / 2.0; rect(x - 0.055, b.y + 0.02, 0.11, 0.07, 0.02, build.color); for k in 0..n { plain_rect(x - n * 0.015 + k * 0.03 + 0.006, b.y + 0.02, if n == 1 { 0.026 } else { 0.016 }, 0.07, "light"); } if build.stripe == n { sign("check", b.x + 0.008, b.y + 0.035, 0.04, 0.04, paint("light")); } }
        else if id.starts_with("hood") {
            let n = parse_int(id.sub_string(4));
            rect(b.x, b.y, b.w, b.h, 0.03, if build.hood == n { paint("good") } else { paint("shade") });
            if n == 0 { text("None", b.x + b.w / 2.0, b.y + b.h / 2.0, 0.04, paint("light")); } else { let g = content("hoods")[n]; goo(#{ name: "hood" + n, x: b.x + b.w / 2.0 - 0.04, y: b.y + 0.034, size: 0.08, color: g.color, mood: "joy" }); sign(g.sign, b.x + b.w / 2.0 - 0.018, b.y + 0.012, 0.036, 0.034, "gold"); }
            if build.hood == n { sign("check", b.x + 0.006, b.y + 0.008, 0.036, 0.036, paint("light")); }
        }
        else if id == "map" { draw_button(b, "Tracks"); } else { draw_button(b, "Race!", paint("good"), true); }
    }
    let words = if this.noted > 0.0 { this.note } else { switch slot { "paint" => "Paint is free. It only changes the look.", "set" => "Whole builds. You only pay for parts you don't have.", "drive" => "What it drives on. None is best everywhere.", "engine" => "A heavy build needs a larger one.", "front" => "What you fire ahead. Laps fill it up again.", "back" => "What you leave behind you.", "springs" => "For jumps, landings, and bends.", "frame" => "How heavy it is, and how much ammo fits.", _ => "How many hits it takes." } };
    text(words, 0.5, 1.441, fits(words, 0.92, 0.04), paint("light"));
}
