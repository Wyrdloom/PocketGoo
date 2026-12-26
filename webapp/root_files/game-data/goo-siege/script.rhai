// Goo Siege. Places are seen from the side, x to the right and y down, with the ground at 0. Stages are written the other way
// up, since that's easier to picture. `things` are what physics() moves now, and what never moves: #{ kind, x, y, w, h, ... }.
// `still` are the castles nothing has come near yet, each #{ box, things }, which cost nothing until a shot wakes them.
// `ammo` is how many goos, spike balls, boulders, trios, and bouncy goos are left. The sling is at 0, 4 up.
// `cam` is the view, as [x, y up, how much is seen across], `goal` where it's on its way to, and `mine` the player's own.
//
// The stages are in `content`, six to a land. A part of one is a list:
//   rock, hull, pad (jelly that keeps still)      x, how high its top is, width, height
//   slope                                         from x, y to x, y
//   wood, stone, ice, jelly                       x, how high its foot is, width, height
//   fizz, barrel, goo, helm, king, balloon        x, how high its foot is
//   tower                                         x, foot, what each floor is made of, and who's on each and on the roof
//   hang                                          what, x, foot, width, height, and how high its rope is tied. 0 is a peg
//   mill                                          x, y, how long its sails are, and how fast they turn

fn start(puzzle) {
    let game = #{ v: 2, stage: 1, reached: 1, stars: [], told: [], talk: [], said: 0, losses: 0, page: 0, before: "aim" };
    game.build();
    game.tell("s1");
    game
}

// A game kept from before the lands
fn catch_up() {
    if this.v == 2 { return; }
    this.v = 2;
    if this.stars == () { this.stars = []; }
    this.stage = max(this.stage ?? 1, 1);
    if this.stars.len() >= this.stage { this.stage = this.stars.len() + 1; }
    this.reached = this.stage; this.told = []; this.talk = []; this.said = 0; this.losses = 0; this.page = 0; this.before = "aim";
    this.build();
    this.tell("s1");
}

/* ---- The tale, told by Twang ---- */

fn play_stage(n) { this.stage = n; this.reached = max(this.reached, n); this.losses = 0; this.build(); this.tell(if n > 24 { "after" } else { "s" + n }); }

/* ---- Stages ---- */

fn by_hand() { 24 }
fn land_of(stage) { min((stage - 1) / 6, 3) }
fn stage_plan(stage) {
    if stage > 24 { return make_level(stage - 24); }
    let one = content(["meadow", "desert", "snow", "gloom"][land_of(stage)])[(stage - 1) % 6];
    one.land = land_of(stage);
    one
}
fn land() { content("lands")[this.where] }

// One made stage: two or three pieces of castle side by side, each with goos of its own
fn make(plan) {
    let land = switch plan.land { "meadow" => 0, "desert" => 1, "snow" => 2, _ => 3 };
    let kinds = [["w", "w", "s"], ["s", "w", "s"], ["i", "w", "i"], ["s", "s", "w"]][land];
    let parts = []; let built = []; let need = 0.0; let x = 11.5;
    let names = [plan.near, if plan.far == plan.near { "cellar" } else { plan.far }];
    if plan.third { names.push(plan.last); }
    for name in names {
        // Nothing goes too far away to hit
        if x > 24.0 { break; }
        // A building that hides a goo no shot can get at, or that takes too many shots, makes way for a more open one
        for other in if random(2) == 0 { [name, "cage", "sentries"] } else { [name, "sentries", "cage"] } {
            let own = building(other, x, plan, kinds);
            let all = parts + own[0];
            let takes = shots(all, built + [other]);
            if takes > 9.0 { continue; }
            parts = all; built.push(other); need = takes; x = own[1];
            break;
        }
    }
    // Too little to pop is made again
    if ways(parts).len() < 3 { return; }
    let ammo = [2, 1, 0, 0, 0];
    ammo[plan.extra] += 1;
    for k in 4..max(4, need.round().to_int()) { ammo[random(3)] += 1; }
    #{ name: "", land: land, ammo: ammo, parts: parts }
}

// One building of a made stage at x, as [its parts, where the next one goes]
fn building(name, x, plan, kinds) {
    let parts = [];
    let floors = max(1, (plan.floors + random() - 0.5).round().to_int());
    let mats = ""; let who = "";
    for f in 0..floors { mats += pick(kinds); who += if f == 0 || random(3) == 0 { "o" } else { "." }; }
    let top = if plan.guards && random(2) == 0 { "h" } else { "o" };
    switch name {
        "tower" => { parts.push(["tower", x, 0, mats, who + if floors < 3 { top } else { "." }]); x += 5.4; }
        "mound" => { let up = 1.6 + random(3); parts.push(["rock", x + 0.2, up, 5.4, up + 1.0]); parts.push(["tower", x + 0.2, up, mats, who + "."]); x += 6.2; }
        "island" => { let up = 4.0 + random(4); parts.push(["rock", x, up, 5.0, 1.3]); parts.push(["tower", x, up, mats.sub_string(0, min(2, floors)), who.sub_string(0, min(2, floors)) + top]); x += 5.8; }
        "wall" => {
            // Behind another building it's lower, or only a steep lob would get at what's behind it
            let high = if x > 12.0 { 2 } else { 3 };
            for k in 0..high { parts.push(["stone", x - 1.4, k * 2.0, 1.5, 2.0]); } parts.push(["goo", x + 0.7, 0]); parts.push(["goo", x + 2.4, 0]); if plan.guards { parts.push(["helm", x - 1.4, high * 2.0]); } x += 5.6;
        }
        "quarry" => { parts.push(["rock", x + 0.4, 11.0, 6.4, 1.0]); parts.push(["hang", "stone", x - 0.9, 5.0, 2.0, 1.8, 10.0]); parts.push(["hang", "stone", x + 2.0, 6.0, 2.0, 1.8, 10.0]); parts.push(["goo", x - 0.9, 0]); parts.push([if plan.guards { "helm" } else { "goo" }, x + 2.0, 0]); x += 6.0; }
        "cage" => { let up = 4.0 + random(3); parts.push(["rock", x, 12.0, 5.0, 1.0]); parts.push(["hang", "wood", x, up, 4.0, 0.45, 11.0]); parts.push(["goo", x - 1.0, up + 0.45]); parts.push(["goo", x + 1.0, up + 0.45]); x += 5.6; }
        "cellar" => { parts.push(["tower", x, 0, mats, "f" + who.sub_string(1) + "o"]); parts.push(["goo", x + 2.9, 0]); x += 6.2; }
        "mill" => { parts.push(["mill", x - 1.6, 9.4, 4.0, if random(2) == 0 { 55 } else { -55 }]); parts.push(["tower", x + 3.4, 0, mats, who + top]); x += 8.4; }
        "cave" => { parts.push(["wood", x + 0.3, 0, 0.7, 4.4]); parts.push(["rock", x + 4.0, 4.4, 1.6, 5.4]); parts.push(["stone", x + 1.05, 4.4, 6.4, 0.7]); parts.push(["goo", x - 1.0, 0]); parts.push(["goo", x + 1.6, 5.1]); x += 7.4; }
        "sentries" => { for k in 0..2 { parts.push(["balloon", x - 0.8 + k * 2.4, 6.0 + random(5)]); } parts.push(["fizz", x + 0.4, 0]); parts.push(["goo", x + 1.8, 0]); x += 5.0; }
        _ => { x += 1.8; parts.push(["slope", x - 1.0, 5.4, x + 4.6, 1.4]); parts.push(["rock", x - 2.4, 5.6, 3.0, 0.9]); for k in 0..2 { parts.push(["barrel", x - 2.9 + k * 1.35, 5.6]); } parts.push(["goo", x + 6.0, 0]); parts.push(["goo", x + 7.4, 0]); x += 9.6; }
    }
    [parts, x]
}

// How many shots a made stage takes someone who aims well enough: more for more goos, for ones that are hard to get at, and
// for buildings that get in the way. The numbers are fitted to about 2,300 games the tests' ordinary player played. 99 when no shot gets at a goo
fn shots(parts, built) {
    let takes = 3.5 + if built.len() > 2 { 0.8 } else { 0.0 };
    for name in built { takes += #{ mill: 2.6, cave: 0.8, quarry: 0.5, barrels: 0.4, island: 0.3, mound: -0.1, sentries: -0.2, tower: -0.3, wall: 0.1, cage: -1.1, cellar: -1.1 }[name]; }
    for way in ways(parts) {
        if way < 0.05 { return 99.0; }
        takes += if way < 0.1 { 1.15 } else if way < 0.25 { 0.85 } else { 0.3 };
    }
    takes
}

// How open the way is to each goo of a made stage, from 0 (always something in between) to 1 (nothing). Four shots are
// followed to it, low and high at two strengths, and each thing on the way lets only part of them by
fn ways(parts) {
    let boxes = []; let foes = [];
    let box = |x, y, w, h, by| [x - w / 2.0 - 0.3, y - 0.3, x + w / 2.0 + 0.3, y + h + 0.3, by];
    for p in parts {
        let x = p[1];
        switch p[0] {
            "rock" => boxes.push(box.call(x, p[2] - p[4], p[3], p[4], 0.0)),
            "slope" => for k in 0..4 { let part = (k + 0.5) / 4.0; boxes.push(box.call(x + (p[3] - x) * part, p[2] + (p[4] - p[2]) * part - 1.0, (p[3] - x) / 4.0, 1.0, 0.0)); },
            "mill" => boxes.push(box.call(x, p[2] - p[3] * 0.3, p[3] * 0.6, p[3] * 0.6, 0.6)),
            "hang" => boxes.push(box.call(p[2], p[3], p[4], p[5], 0.4)),
            "goo" | "helm" => foes.push([x, p[2] + 0.6]),
            "balloon" => foes.push([x, p[2] + 1.4]),
            "fizz" | "barrel" => {}
            "tower" => {
                let y = p[2];
                for f in 0..=p[3].len() {
                    if f < p[4].len() && "oh".contains(p[4].sub_string(f, 1)) { foes.push([x, y + 0.6]); }
                    if f == p[3].len() { break; }
                    for side in [-1.5, 1.5] { boxes.push(box.call(x + side, y, 0.7, 2.2, if p[3].sub_string(f, 1) == "s" { 0.35 } else { 0.6 })); }
                    boxes.push(box.call(x, y + 2.2, 4.0, 0.45, 0.6));
                    y += 2.65;
                }
            }
            _ => boxes.push(box.call(x, p[2], p[3], p[4], if p[0] == "stone" { 0.3 } else { 0.5 }))
        }
    }
    foes.map(|foe| {
        let x = foe[0]; let up = foe[1] - sling_y(); let open = 0.0;
        for v in [20.5, 24.0] { for way in [-1.0, 1.0] {
            let inside = v * v * v * v - 14.0 * (14.0 * x * x + 2.0 * up * v * v);
            if inside < 0.0 { continue; }
            let slope = (v * v + way * inside.sqrt()) / (14.0 * x);
            let bend = 7.0 * (1.0 + slope * slope) / (v * v);
            let by = if way < 0.0 { 0.33 } else { 0.17 };
            for b in boxes {
                // What it hangs in or stands on is not in the way
                if b[0] > x || (x < b[2] && foe[1] > b[1] && foe[1] < b[3] && b[4] > 0.0) { continue; }
                let end = min(b[2], x);
                let one = sling_y() + b[0] * (slope - bend * b[0]);
                let two = sling_y() + end * (slope - bend * end);
                if max(one, two) > b[1] && min(one, two) < b[3] { by *= b[4]; }
            }
            open += by;
        } }
        open
    })
}

fn build() {
    this.phase = "aim"; this.time = 0.0; this.left = 0.0; this.wait = 0.0; this.since = 0.0; this.rest = 0.0; this.angle = 38.0; this.power = 0.75; this.tug = (); this.held = 0.0; this.shots = 0; this.next_id = 1; this.booms = []; this.woke = 0; this.free = false; this.looks = (); this.helped = false;
    let plan = stage_plan(this.stage);
    this.where = plan.land; this.name = plan.name;
    this.ammo = plan.ammo;
    this.given = plan.ammo.reduce(|sum, n| sum + n, 0);
    this.chosen = 0;
    for i in 0..5 { if this.ammo[i] > 0 { this.chosen = i; break; } }
    this.things = []; this.still = []; this.mills = [];
    // What never moves comes first, so its place in the list never changes
    this.floors = plan.floors ?? [[-40.0, 70.0]];
    for f in this.floors { this.things.push(fixed("floor", (f[0] + f[1]) / 2.0, 1.5, f[1] - f[0], 3.0)); }
    for p in plan.parts { if p[0] == "rock" || p[0] == "hull" || p[0] == "pad" || p[0] == "slope" || p[0] == "mill" { this.lay(p); } }
    for p in plan.parts { if p[0] != "rock" && p[0] != "hull" && p[0] != "pad" && p[0] != "slope" && p[0] != "mill" { this.lay(p); } }
    // How far the stage goes
    let far = 14.0; let high = 8.0;
    for i in this.floors.len()..this.things.len() { let t = this.things[i]; far = max(far, t.x + t.w / 2.0); high = max(high, -t.y + t.h / 2.0); }
    this.far = far; this.high = high;
    // Everything settles before anyone sees it
    for i in 0..25 { this.things = physics(this.things, 14.0, 0.02); }
    this.settle();
    this.foes = this.count();
    this.all = this.foes;
    this.goal = [0.21 * this.whole(), sling_y() + 0.27 * this.whole(), this.whole()];
    this.cam = this.goal; this.mine = this.goal;
}

fn fixed(kind, x, y, w, h) { #{ kind: kind, x: x * 1.0, y: y * 1.0, w: w * 1.0, h: h * 1.0, angle: 0.0, fixed: true, grip: 0.8, bounce: 0.05 } }

fn lay(p) {
    let x = p[1];
    switch p[0] {
        "rock" | "hull" => this.things.push(fixed(p[0], x, -p[2] + p[4] / 2.0, p[3], p[4])),
        "pad" => { let t = fixed("pad", x, -p[2] + p[4] / 2.0, p[3], p[4]); t.bounce = 0.85; this.things.push(t); }
        "slope" => {
            let long = distance(p[1], p[2], p[3], p[4]);
            let t = fixed("slope", (p[1] + p[3]) / 2.0, -(p[2] + p[4]) / 2.0 + 0.4, long, 0.8);
            t.angle = asin((p[2] - p[4]) / long).to_degrees();
            this.things.push(t);
        }
        "mill" => for k in 0..2 { let t = fixed("mill", x, -p[2], p[3], 0.5); t.spin = p[4] * 1.0; t.angle = k * 90.0 + 20.0; t.bounce = 0.4; this.mills.push(this.things.len()); this.things.push(t); },
        "goo" => this.foe(x, p[2], "goo"),
        "helm" => this.foe(x, p[2], "helm"),
        "king" => this.foe(x, p[2], "king"),
        "balloon" => { this.foe(x, p[2], "goo"); let i = this.things.len() - 1; this.things[i].fixed = true; this.things[i].rope = p[2] + 3.0; this.things[i].balloon = true; }
        "fizz" => this.piece("fizz", x, p[2], 1.3, 1.3),
        "barrel" => this.barrel(x, p[2]),
        "hang" => { this.piece(p[1], p[2], p[3], p[4], p[5]); let i = this.things.len() - 1; this.things[i].fixed = true; this.things[i].rope = p[6]; }
        "tower" => {
            let y = p[2];
            let mats = p[3];
            for f in 0..mats.len() {
                let m = mats.sub_string(f, 1);
                if m == "S" { this.piece("stone", x, y, 3.6, 1.4); y += 1.4; continue; }
                let kind = switch m { "s" => "stone", "i" => "ice", "j" => "jelly", _ => "wood" };
                for side in [-1.5, 1.5] { this.piece(kind, x + side, y, 0.7, 2.2); }
                this.piece(if kind == "stone" || kind == "jelly" { "wood" } else { kind }, x, y + 2.2, 4.0, 0.45);
                this.someone(p[4].sub_string(f, 1), x, y);
                y += 2.65;
            }
            this.someone(p[4].sub_string(mats.len(), 1), x, y);
        }
        _ => this.piece(p[0], x, p[2], p[3], p[4])
    }
}
fn someone(who, x, y) { switch who { "o" => this.foe(x, y, "goo"), "h" => this.foe(x, y, "helm"), "k" => this.foe(x, y, "king"), "f" => this.piece("fizz", x, y, 1.3, 1.3), "b" => this.barrel(x, y), _ => {} } }

fn loose(kind, x, y, w, h) { let id = this.next_id; this.next_id += 1; #{ kind: kind, id: id, x: x * 1.0, y: y * 1.0, w: w * 1.0, h: h * 1.0, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, grip: 0.8, bounce: 0.02 } }
fn foe(x, y, who) {
    let size = if who == "king" { 1.75 } else { 1.2 };
    let t = this.loose("foe", x, -y - size / 2.0, size, size);
    t.ball = true; t.grip = 0.9; t.weight = 0.8; t.who = who; t.hp = switch who { "king" => 3, "helm" => 2, _ => 1 }; t.under = 0.0; t.safe = 0.0;
    this.things.push(t);
}
fn barrel(x, y) { let t = this.loose("barrel", x, -y - 0.65, 1.3, 1.3); t.ball = true; t.grip = 0.6; t.weight = 2.0; this.things.push(t); }
fn piece(kind, x, y, w, h) {
    let t = this.loose(kind, x, -y - h / 2.0, w, h);
    t.weight = switch kind { "stone" => 1.8, "ice" => 1.0, "jelly" => 0.6, "fizz" => 0.7, _ => 0.8 };
    t.look = random(3);
    if kind == "ice" { t.grip = 0.06; }
    if kind == "jelly" { t.bounce = 0.8; }
    this.things.push(t);
}

// Puts what lies still into castles that are left alone until something comes near
fn settle() {
    let stay = [];
    let groups = this.still;
    for t in this.things {
        if t.fixed == true { stay.push(t); continue; }
        t.vx = 0.0; t.vy = 0.0; t.spin = 0.0; t.touches = [];
        let r = if t.ball == true { t.w / 2.0 } else { distance(0, 0, t.w, t.h) / 2.0 };
        let box = [t.x - r, t.y - r, t.x + r, t.y + r];
        let mine = [t];
        let i = groups.len() - 1;
        while i >= 0 {
            let g = groups[i].box;
            if box[0] < g[2] + 0.3 && box[2] > g[0] - 0.3 && box[1] < g[3] + 0.3 && box[3] > g[1] - 0.3 {
                mine = groups[i].things + mine;
                box = [min(box[0], g[0]), min(box[1], g[1]), max(box[2], g[2]), max(box[3], g[3])];
                groups.remove(i);
            }
            i -= 1;
        }
        groups.push(#{ box: box, things: mine });
    }
    this.things = stay;
    this.still = groups;
}

/* ---- The view ---- */

fn sling_y() { 4.0 }
// All of the stage, with the sling where a thumb has room to pull
fn whole() { max((this.far + 1.0) / 0.71, 19.0) }
fn nearest() { 11.0 }
// Where the sling is in a view
fn sling_in(cam) { [0.5 - cam[0] / cam[2], 0.75 + (cam[1] - sling_y()) / cam[2]] }

fn most_right(wide) { max(0.21 * wide, this.far + 1.5 - 0.45 * wide) }
fn keep_in(cam) {
    let w = limit(cam[2], nearest(), this.whole());
    [limit(cam[0], 0.0, this.most_right(w)), limit(cam[1], 0.1 * w, max(sling_y() + 0.29 * w, this.high - 0.3 * w)), w]
}
// The sling is either far enough from every edge for a full pull, or out of sight
fn with_room(cam) {
    let c = this.keep_in(cam);
    let at = sling_in(c);
    if at[0] < 0.29 && at[0] > -0.07 { c[0] = if at[0] > 0.08 || this.most_right(c[2]) < 0.58 * c[2] { 0.21 * c[2] } else { 0.58 * c[2] }; }
    if sling_in(c)[0] >= 0.28 { c[1] = limit(c[1], sling_y() - 0.3 * c[2], sling_y() + 0.29 * c[2]); }
    c
}
fn see(cam) { this.goal = this.with_room(cam); }
fn to_sling() { let w = min(16.0, this.whole()); this.see([0.21 * w, sling_y() + 0.27 * w, w]); }
fn can_pull() { let at = sling_in(this.cam); at[0] > 0.27 && at[0] < 0.75 && at[1] > 0.4 && at[1] < 1.07 }

fn zoom(by) {
    let from = this.goal;
    let w = limit(from[2] * by, nearest(), this.whole());
    if by > 1.0 { w = this.whole(); }
    this.see(if by > 1.0 { [0.21 * w, sling_y() + 0.27 * w, w] } else if sling_in(from)[0] >= 0.28 {
        // (The sling stays where it is, so a shot can go on being lined up)
        let at = sling_in(from);
        [(0.5 - at[0]) * w, sling_y() + (at[1] - 0.75) * w, w]
    } else { [from[0], from[1], w] });
}

fn move_view(seconds) {
    if this.tug != () || this.looks != () { return; }
    if this.phase == "fly" && !this.free {
        // It goes along with the shot, and stays where that ended
        for t in this.things { if t.kind == "shot" { let w = max(16.0, this.whole() * 0.68); this.lead = max(this.lead ?? 0.0, t.x); this.goal = this.keep_in([max(this.lead, 0.21 * w), -t.y * 0.5 + 0.28 * w, w]); break; } }
    }
    let part = min(seconds * 4.5, 1.0);
    for i in 0..3 { let d = this.goal[i] - this.cam[i]; if abs(d) < 0.004 { this.cam[i] = this.goal[i]; } else { this.cam[i] += d * part; } }
}

fn look() {
    let c = this.cam;
    let far = c[2] * 1.866;
    camera(c[0], c[1] + far * 0.12, far, c[0], c[1], 0.0, 30);
}

/* ---- Aiming ---- */

fn speed() { 8.0 + this.power * 16.0 }
// How far across the view a full pull goes, however near or far it's seen from
fn full_pull() { 0.22 }

fn on_press(x, y) {
    if this.phase == "won" || this.phase == "lost" || this.phase == "map" || this.talking() { return false; }
    let at = sling_in(this.cam);
    if this.phase == "aim" && this.can_pull() && distance(x, y, at[0], at[1]) < 0.115 {
        // (It's pulled from the sling itself, give or take, so there's always room for all of it)
        let off = distance(x, y, at[0], at[1]);
        let by = if off > 0.03 { 0.03 / off } else { 1.0 };
        this.tug = [at[0] + (x - at[0]) * by, at[1] + (y - at[1]) * by, x, y];
        this.held = 0.0; this.kept = this.power;
        this.goal = this.cam;
        return true;
    }
    this.looks = [x, y, this.cam[0], this.cam[1]];
    if this.phase == "fly" { this.free = true; }
    true
}

fn on_move(x, y) {
    if this.looks != () {
        let l = this.looks;
        this.cam = this.keep_in([l[2] - (x - l[0]) * this.cam[2], l[3] + (y - l[1]) * this.cam[2], this.cam[2]]);
        this.goal = this.cam;
        return true;
    }
    if this.tug == () || this.phase != "aim" { return true; }
    if this.tug.len() == 4 { if distance(x, y, this.tug[2], this.tug[3]) < 0.02 { return true; } this.tug = [this.tug[0], this.tug[1]]; }
    let dx = this.tug[0] - x;
    let dy = y - this.tug[1];
    let far = distance(0, 0, dx, dy);
    this.held = limit((far - 0.02) / (full_pull() - 0.02), 0.0, 1.0);
    this.power = this.held;
    if far > 0.02 { this.angle = limit(atan(dy, dx).to_degrees(), -35.0, 88.0); }
    true
}

fn on_release(x, y) {
    if this.looks != () { this.looks = (); this.goal = this.with_room(this.cam); return true; }
    if this.tug == () { return true; }
    this.tug = ();
    // (Put back in the sling, it isn't launched)
    if this.held < 0.1 || this.phase != "aim" { this.power = this.kept ?? 0.75; this.held = 0.0; return true; }
    this.launch();
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.phase == "map" || this.phase == "won" || this.phase == "lost" { return false; }
    switch key {
        "1" | "2" | "3" | "4" | "5" => this.choose(parse_int(key) - 1),
        "e" => { for k in 1..5 { if this.ammo[(this.chosen + k) % 5] > 0 { return this.choose((this.chosen + k) % 5); } } true }
        "z" => { sound("tap"); this.zoom(if this.goal[2] < nearest() + 0.5 { 9.0 } else { 0.7 }); true }
        "c" => { sound("tap"); this.to_sling(); true }
        " " => { if this.phase != "aim" { return true; } if !this.can_pull() { this.to_sling(); return true; } this.power = max(this.power, 0.1); this.launch(); true }
        // (Held, they turn it or move the view a little each moment)
        "ArrowUp" | "ArrowDown" | "ArrowLeft" | "ArrowRight" | "w" | "a" | "s" | "d" | "v" => true,
        _ => false
    }
}

fn choose(i) { sound("tap"); if this.phase == "won" || this.phase == "lost" || this.ammo[i] == 0 { return false; } this.chosen = i; true }

fn sizes() { [1.15, 1.0, 1.55, 0.8, 1.15] }
fn ammo_names() { ["Goo", "Spike ball", "Boulder", "Three little goos", "Bouncy goo"] }

fn launch() {
    let a = this.angle.to_radians();
    let i = this.chosen;
    let from = this.held_at();
    this.ammo[i] -= 1; this.shots += 1;
    let all = if i == 3 { [0.0, 0.1, -0.1] } else { [0.0] };
    for by in all {
        let t = this.loose("shot", 0.0, -sling_y(), sizes()[i], sizes()[i]);
        if by != 0.0 { t.y -= by * 9.0; }
        t.ammo = i; t.ball = true; t.vx = cos(a + by) * this.speed(); t.vy = -sin(a + by) * this.speed(); t.spin = 200.0; t.grip = 0.5; t.bounce = if i == 4 { 0.8 } else { 0.2 }; t.weight = [2.0, 1.4, 6.0, 2.4, 1.8][i]; t.age = 0.0; t.from = [from[0], -from[1] - by * 9.0];
        this.things.push(t);
    }
    this.mine = this.goal; this.free = false; this.lead = 0.0; this.held = 0.0;
    this.phase = "fly"; this.since = 0.0; this.rest = 0.0; this.left = 0.0;
    sound("go");
}

fn left_over() { this.ammo.reduce(|sum, n| sum + n, 0) }

fn buttons() {
    if this.phase == "won" { return [["on", if this.stage == 24 { "Beyond the castle" } else { "Next stage" }], ["again", "Again", "Play this stage again"], ["map", "Map", "Map of stages"]]; }
    let all = [["more", "Two Goos More", "Two goos more, with the stage as it is, for one star"], ["again", "Again", "Start this stage again"], ["map", "Map", "Map of stages"]];
    if this.losses >= 2 { all[2] = ["help", "Help", "Try again with a boulder and a spike ball more"]; }
    all
}
fn small(id, x, y, label) { #{ id: id, x: x, y: y, w: 0.11, h: 0.11, label: label } }
fn spots() {
    this.catch_up();
    if this.talking() { return talk_spots(); }
    if this.phase == "map" { return map_spots(this.map()) + this.page_spots(); }
    if this.phase == "won" || this.phase == "lost" { return if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }; }
    let all = this.ammo_spots();
    let g = this.goal;
    if this.phase == "aim" && g[2] < this.whole() - 0.1 { all.push(small("out", 0.61, 1.195, "See the whole stage")); }
    if this.phase == "aim" && g[2] > nearest() + 0.1 { all.push(small("in", 0.735, 1.195, "Come closer")); }
    if this.phase == "aim" { all.push(small("sling", 0.86, 1.195, "Back to the sling")); }
    all.push(small("map", 0.86, 0.135, "Map of stages"));
    if this.shots > 0 { all.push(again_button("Start this stage again")); }
    all
}
fn ammo_spots() {
    let all = []; let n = 0;
    for i in 0..5 { if this.ammo[i] > 0 { n += 1; } }
    let w = min(0.27, (0.94 - (n - 1) * 0.02) / max(n, 1));
    let x = 0.5 - (n * w + (n - 1) * 0.02) / 2.0;
    for i in 0..5 { if this.ammo[i] > 0 { all.push(#{ id: "a" + i, x: x, y: 1.32, w: w, h: 0.15, label: ammo_names()[i] + ", " + this.ammo[i] + " left" }); x += w + 0.02; } }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    if id.len() == 2 && id.starts_with("a") { return this.choose(parse_int(id.sub_string(1))); }
    if this.phase == "map" {
        sound("tap");
        switch id {
            "back" => { this.page = max(this.page - 1, 0); }
            "forth" => { this.page = min(this.page + 1, 3); }
            "close" => { this.phase = this.before; }
            _ => { let n = map_choice(this.map(), id); if n < 1 { return false; } this.play_stage(n); }
        }
        return true;
    }
    sound("tap");
    switch id {
        "map" => { this.before = this.phase; this.phase = "map"; this.page = land_of(this.stage); }
        "out" => this.zoom(9.0),
        "in" => this.zoom(0.7),
        "sling" => this.to_sling(),
        "on" => this.play_stage(this.stage + 1),
        "more" => { this.ammo[0] += 2; this.chosen = 0; this.helped = true; this.phase = "aim"; this.since = 0.0; this.rest = 0.0; this.to_sling(); }
        "help" => { this.build(); this.ammo[1] += 1; this.ammo[2] += 1; this.helped = true; }
        _ => this.build()
    }
    true
}

fn map() { #{ each: "Stage", places: map_places(6, 0.2, 0.47, 0.6, 0.7), names: this.map_names(), first: this.page * 6 + 1, stars: this.stars, reached: this.reached, now: this.stage, size: 0.15, far: if this.page == 3 { "Stage " + this.reached }, far_color: "king", far_says: "Stage " + this.reached + ", beyond the castle", back_says: "Back to stage " + this.stage } }
fn map_names() { let all = []; for one in content(["meadow", "desert", "snow", "gloom"][this.page]) { all.push(one.name); } all }
fn page_spots() {
    let all = [];
    if this.page > 0 { all.push(#{ id: "back", x: 0.03, y: 0.03, w: 0.13, h: 0.13, label: "The land before" }); }
    if this.page < 3 { all.push(#{ id: "forth", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "The next land" }); }
    all
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    if this.v != 2 { return true; }
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if (this.tug != () || this.looks != ()) && fingers().len() == 0 && !demo() {
        if this.tug != () { this.tug = (); this.held = 0.0; this.power = this.kept ?? 0.75; }
        this.looks = ();
    }
    if this.talk_frame(seconds) { return true; }
    if this.phase == "map" { return false; }
    this.wait = max(this.wait - seconds, 0.0);
    this.time += seconds;
    let by = min(seconds, 0.05);
    this.move_view(by);
    let up = (if held("ArrowUp") { 1 } else { 0 }) - (if held("ArrowDown") { 1 } else { 0 });
    let more = (if held("ArrowRight") { 1 } else { 0 }) - (if held("ArrowLeft") { 1 } else { 0 });
    let look = held("v");
    let gx = (if held("d") { 1 } else { 0 }) - (if held("a") { 1 } else { 0 }) + if look { more } else { 0 };
    let gy = (if held("w") { 1 } else { 0 }) - (if held("s") { 1 } else { 0 }) + if look { up } else { 0 };
    if gx != 0 || gy != 0 {
        if this.tug == () { this.cam = this.keep_in([this.cam[0] + gx * by * this.cam[2] * 0.8, this.cam[1] + gy * by * this.cam[2] * 0.8, this.cam[2]]); this.goal = this.cam; this.roams = true; if this.phase == "fly" { this.free = true; } }
    } else if this.roams == true { this.roams = false; this.goal = this.with_room(this.cam); }
    if this.phase == "aim" {
        for i in this.mills { this.things[i].angle = (this.things[i].angle + this.things[i].spin * by) % 360.0; }
        if !look && this.tug == () && (up != 0 || more != 0) { this.angle = limit(this.angle + up * by * 30.0, -35.0, 88.0); this.power = limit(this.power + more * by * 0.4, 0.1, 1.0); }
        return true;
    }
    // Always in the same small steps, so a shot goes the same way on every device
    this.left = min(this.left + seconds, 0.1);
    while this.left >= 0.02 { this.left -= 0.02; if this.phase == "fly" || this.wait > 0.0 { this.step(); } }
    true
}

fn puff(x, y, color, many) { this.look(); let at = on_screen(x, -y, 0.0); if at != () { burst(at.x, at.y, color, many); } }

// What hangs falls, once its rope is cut, its balloon pops, or it's hit
fn let_fall(i) { this.things[i].fixed = false; this.things[i].rope = (); if this.things[i].balloon == true { this.things[i].balloon = false; this.puff(this.things[i].x, this.things[i].y - 2.6, "balloon", 14); sound("pop"); } else { sound("snap"); } }

fn boom(x, y) {
    sound("boom"); shake(0.6); this.puff(x, y, "fire", 34); this.puff(x, y, "spike", 16);
    this.wake([x - 3.6, y - 3.6, x + 3.6, y + 3.6]);
    let gone = [];
    for i in this.floors.len()..this.things.len() {
        let kind = this.things[i].kind;
        if this.things[i].fixed == true && this.things[i].rope == () { continue; }
        let tx = this.things[i].x; let ty = this.things[i].y;
        let far = max(distance(tx, ty, x, y), 0.01);
        if far > 3.6 { continue; }
        if this.things[i].fixed == true { this.let_fall(i); }
        if kind == "fizz" { if this.things[i].lit == () { this.things[i].lit = 0.12; } }
        else if far < 2.0 && kind != "shot" && kind != "jelly" && kind != "barrel" { if kind == "foe" { if this.hurt(i) { gone.push(i); } } else { gone.push(i); this.puff(tx, ty, kind, 10); } }
        this.things[i].vx += (tx - x) / far * (4.0 - far) * 3.2;
        this.things[i].vy += (ty - y) / far * (4.0 - far) * 3.2 - 1.5;
    }
    for k in 1..=gone.len() { this.things.remove(gone[gone.len() - k]); }
}

// Pops a goo, or knocks off its helmet. True when it's gone
fn hurt(i) {
    let t = this.things[i];
    if t.safe > 0.0 { return false; }
    if t.hp <= 1 { this.beat(t); return true; }
    this.things[i].hp -= 1; this.things[i].safe = 0.5; this.things[i].under = 0.0;
    this.puff(t.x, t.y, if t.who == "king" { "king" } else { "steel" }, 12); sound("thud");
    false
}

fn wake(box) {
    let i = this.still.len() - 1;
    while i >= 0 {
        let g = this.still[i].box;
        if box[0] < g[2] && box[2] > g[0] && box[1] < g[3] && box[3] > g[1] { this.things += this.still[i].things; this.still.remove(i); }
        i -= 1;
    }
}

fn step() {
    for i in this.mills { this.things[i].angle = (this.things[i].angle + this.things[i].spin * 0.02) % 360.0; }
    let now = physics(this.things, 14.0, 0.02);
    this.since += 0.02;
    let fastest = 0.0;
    let gone = [];
    let fall = [];
    let box = [1000.0, 1000.0, -1000.0, -1000.0];
    let shots = [];
    for i in this.floors.len()..now.len() {
        let hit = now[i].hit;
        if now[i].fixed == true {
            if now[i].rope != () && hit > 2.0 { fall.push(i); if now[i].kind != "foe" { continue; } } else { continue; }
        }
        let kind = now[i].kind;
        let x = now[i].x; let y = now[i].y;
        let v = abs(now[i].vx) + abs(now[i].vy);
        if v > fastest { fastest = v; }
        if v > 0.3 || kind == "shot" { box[0] = min(box[0], x); box[1] = min(box[1], y); box[2] = max(box[2], x); box[3] = max(box[3], y); }
        if y > 2.0 || x > this.far + 9.0 || x < -14.0 {
            gone.push(i);
            if y > 2.0 { sound("splash"); this.puff(x, 1.6, "splash", 14); }
            if kind == "foe" { this.beat(now[i]); }
            continue;
        }
        if kind == "foe" {
            let on_it = false;
            if now[i].touches.len() > 0 { for k in now[i].touches { let other = this.things[k].kind; if other != "foe" && this.things[k].y < y - now[i].w * 0.2 { on_it = true; } } }
            now[i].under = if on_it { now[i].under + 0.02 } else { 0.0 };
            if now[i].safe > 0.0 { now[i].safe -= 0.02; }
            // (What lands on one that's standing hardly moves it, so what counts is how fast the two met. Something left lying on it squashes it)
            else if hit > 3.0 || now[i].under > 0.3 {
                if now[i].hp <= 1 { gone.push(i); this.beat(now[i]); }
                else { now[i].hp -= 1; now[i].safe = 0.5; now[i].under = 0.0; this.puff(x, y, if now[i].who == "king" { "king" } else { "steel" }, 12); sound("thud"); }
            }
            continue;
        }
        if kind == "shot" {
            now[i].age += 0.02;
            shots.push(i);
            if hit > 2.5 { sound("thud"); this.puff(x, y, shot_color(now[i].ammo), 8); if now[i].ammo == 1 { this.booms.push([x, y]); gone.push(i); continue; } }
            if now[i].age > 6.0 || (now[i].age > 1.0 && v < 0.25) { gone.push(i); this.puff(x, y, shot_color(now[i].ammo), 12); }
            continue;
        }
        if now[i].lit != () { now[i].lit -= 0.02; if now[i].lit <= 0.0 { gone.push(i); this.booms.push([x, y]); } continue; }
        if hit < 2.0 { continue; }
        // How hard it was hit
        let jolt = distance(now[i].vx, now[i].vy, this.things[i].vx, this.things[i].vy + 0.28);
        switch kind {
            "wood" => if jolt > 5.0 { gone.push(i); sound("crack"); this.puff(x, y, "wood", 14); },
            "stone" => if jolt > 8.0 { gone.push(i); sound("smash"); this.puff(x, y, "stone", 16); },
            "ice" => if jolt > 4.2 { gone.push(i); sound("glass"); this.puff(x, y, "ice", 16); },
            "fizz" => if jolt > 2.5 || hit > 4.5 { gone.push(i); this.booms.push([x, y]); },
            "barrel" => if jolt > 11.0 { gone.push(i); sound("crack"); this.puff(x, y, "barrel", 14); },
            _ => {}
        }
    }
    this.things = now;
    // A shot that flies through a rope cuts it, and one that touches a balloon pops it
    if shots.len() > 0 { for i in this.floors.len()..this.things.len() {
        let rope = this.things[i].rope;
        if rope == () || rope == 0 || fall.contains(i) { continue; }
        for k in shots {
            let s = this.things[k];
            if if this.things[i].balloon == true { distance(s.x, s.y, this.things[i].x, this.things[i].y - 2.4) < 0.8 + s.w / 2.0 } else { abs(s.x - this.things[i].x) < s.w / 2.0 + 0.25 && s.y > -rope && s.y < this.things[i].y } { fall.push(i); break; }
        }
    } }
    for i in fall { if !gone.contains(i) { this.let_fall(i); fastest = 9.0; box = [min(box[0], this.things[i].x - this.things[i].w), min(box[1], this.things[i].y - 1.6), max(box[2], this.things[i].x + this.things[i].w), max(box[3], this.things[i].y + 1.0)]; } }
    for k in 1..=gone.len() { this.things.remove(gone[gone.len() - k]); }
    let booms = this.booms;
    this.booms = [];
    for b in booms { this.boom(b[0], b[1]); fastest = 9.0; }
    if this.still.len() > 0 && box[0] < 900.0 { this.wake([box[0] - 1.6, box[1] - 1.6, box[2] + 1.6, box[3] + 1.6]); }
    if this.phase != "fly" { return; }
    this.rest = if fastest < 0.5 { this.rest + 0.02 } else { 0.0 };
    this.foes = this.count();
    if this.foes == 0 {
        this.phase = "won"; this.wait = 1.1; this.losses = 0;
        while this.stars.len() < this.stage { this.stars.push(0); }
        this.stars[this.stage - 1] = max(this.stars[this.stage - 1], this.earned());
        this.reached = max(this.reached, this.stage + 1);
        sound("win");
        fireworks(["hero", "star", "foe", "spike"], 0.4);
        if this.stage == 24 { this.tell("end"); }
    } else if this.rest > 0.4 || this.since > 11.0 {
        let i = this.things.len() - 1;
        while i >= 0 { if this.things[i].kind == "shot" { this.things.remove(i); } i -= 1; }
        this.settle();
        if this.left_over() == 0 { this.phase = "lost"; this.wait = 0.5; this.losses += 1; sound("lose"); }
        else {
            this.phase = "aim"; this.goal = this.mine;
            if this.ammo[this.chosen] == 0 { for k in 0..5 { if this.ammo[k] > 0 { this.chosen = k; break; } } }
        }
    }
}

fn shot_color(ammo) { ["hero", "spike", "boulder", "trio", "bouncy"][ammo] }

fn beat(t) { sound("pop"); this.puff(t.x, t.y, if t.who == "king" { "king" } else { "foe" }, 22); this.look(); let at = on_screen(t.x, -t.y, 0.0); if at != () { rise("Pop!", limit(at.x, 0.1, 0.9), at.y - 0.05, 0.06, "light"); } }

fn earned() { if this.helped { 1 } else { limit(this.left_over() + 1, 1, 3) } }
/* ---- A demo ---- */

// Shots that take some of the hand-made stages well, as [which ammo, angle, power]. A shot always goes the same way, so
// these go on working until their stage is changed, and then the demo aims for itself
fn demo_shots(stage) {
    switch stage {
        2 => [[0, 77.3, 1.0], [0, -11.0, 0.9], [0, 6.2, 1.0]],
        3 => [[0, 34.4, 0.6], [1, 18.5, 1.0]],
        4 => [[0, -1.3, 1.0], [0, 6.7, 1.0]],
        6 => [[0, 12.9, 0.6], [0, 28.2, 1.0], [1, 18.8, 0.9]],
        7 => [[2, 7.9, 0.9]],
        8 => [[0, 4.3, 0.6], [0, -2.7, 0.9], [1, 79.3, 1.0]],
        10 => [[0, 1.9, 1.0], [3, 78.4, 1.0], [3, 71.6, 1.0]],
        11 => [[2, -1.6, 1.0]],
        13 => [[0, 32.1, 0.9], [0, -10.9, 0.9], [0, 5.3, 0.9]],
        14 => [[4, 26.8, 0.75], [4, -1.1, 0.75], [4, 7.1, 0.75]],
        16 => [[3, 44.1, 0.75], [2, 72.0, 1.0], [1, 15.2, 0.9]],
        17 => [[0, 30.1, 0.9], [0, 68.2, 0.9]],
        18 => [[0, -9.1, 0.75], [0, -6.0, 1.0], [2, 45.1, 1.0]],
        _ => []
    }
}
// Stages whose shots and those of the next one are above, and have something to see
fn demo_starts() { [2, 3, 6, 7, 10, 13, 16, 17] }

fn watch_start() {
    this.hush();
    this.first = demo_starts()[random(demo_starts().len())];
    this.stars = [];
    for i in 1..this.first { this.stars.push(3); }
    this.reached = this.first; this.told = []; this.seen = false;
    this.play_stage(this.first);
}

// The next shot to take: one that's known, or else an arc to a red goo
fn demo_shot() {
    let known = demo_shots(this.stage);
    if this.shots < known.len() && this.ammo[known[this.shots][0]] > 0 { return known[this.shots]; }
    let ammo = 0; for i in 0..5 { if this.ammo[i] > 0 { ammo = i; break; } }
    let foes = [];
    for t in this.things { if t.kind == "foe" { foes.push(t); } }
    for g in this.still { for t in g.things { if t.kind == "foe" { foes.push(t); } } }
    if foes.len() == 0 { return [ammo, 40.0, 0.8]; }
    let foe = foes[this.shots % foes.len()];
    let power = [0.9, 1.0, 0.75][this.shots % 3];
    let v = 8.0 + power * 16.0; let x = foe.x; let up = -foe.y - sling_y();
    let inside = v * v * v * v - 14.0 * (14.0 * x * x + 2.0 * up * v * v);
    let angle = if inside < 0.0 || x <= 0.0 { 42.0 } else { atan((v * v + (if this.shots % 2 == 0 { -1.0 } else { 1.0 }) * inside.sqrt()) / (14.0 * x)).to_degrees() };
    [ammo, limit(angle, -35.0, 80.0), power]
}

fn next_press() {
    if this.talking() { return (); }
    if this.phase == "map" {
        let id = if this.page < land_of(min(this.reached, 24)) { "forth" } else { "stop" + this.reached };
        return #{ act: ["spot", id], aim: 1.2, rest: 0.8 };
    }
    if this.phase == "won" || this.phase == "lost" {
        if this.wait > 0.0 { return (); }
        // (Two stages taken, and then another game begins. The map is looked at after the first)
        if this.phase == "won" && this.stage > this.first {
            if !this.seen { this.seen = true; return ["wait", 4.0]; }
            return "next";
        }
        if this.phase == "won" { return #{ act: ["spot", "map"], aim: 1.8, rest: 1.0 }; }
        return if this.losses > 2 { "next" } else { #{ act: ["spot", "more"], aim: 1.2, rest: 0.6 } };
    }
    if this.phase != "aim" { return (); }
    let shot = this.demo_shot();
    if this.chosen != shot[0] { return ["spot", "a" + shot[0]]; }
    if !this.can_pull() { return ["spot", "sling"]; }
    // The sling is drawn back little by little, and the dots show the way, before it's let go
    if this.tug == () { this.tug = [0.0, 0.0]; this.drawn = 0; this.held = 0.15; this.power = 0.15; this.angle = 20.0; }
    this.drawn += 1;
    // (The arc swings past where it'll go and back, and the pull builds past and back too)
    if this.drawn <= 22 {
        let part = this.drawn / 22.0;
        this.angle = lined_up(20.0, shot[1] * 1.0, if this.shots % 2 == 0 { 9.0 } else { -9.0 }, part);
        this.power = built_up(0.15, shot[2] * 1.0, part); this.held = this.power;
        return ["wait", 0.08];
    }
    if this.drawn == 23 { this.angle = shot[1] * 1.0; this.power = shot[2] * 1.0; this.held = this.power; return ["wait", 0.7]; }
    this.tug = ();
    this.launch();
    ["wait", 0.5]
}

fn finished() { false }
fn count() { let n = 0; for i in 0..this.things.len() { if this.things[i].kind == "foe" { n += 1; } } for g in this.still { for t in g.things { if t.kind == "foe" { n += 1; } } } n }
fn status() {
    if this.v != 2 { return ""; }
    if this.phase == "map" { return "Map of " + content("lands")[this.page].name; }
    "Stage " + this.stage + if this.name == "" { "" } else { ", " + this.name } + ". " + counted(this.foes, "red goo") + " left, " + counted(this.left_over(), "shot") + " left"
}

/* ---- Drawing ---- */

fn draw() {
    this.catch_up();
    if this.phase == "map" { this.draw_map(); return; }
    this.look();
    let land = this.land();
    sky(land.sky[0], land.sky[1]);
    // (Hills fade the further back they stand, so what can be hit stands out from them)
    let far = this.cam[2] * 1.866; haze(land.sky[1], far + 12.0, far + 95.0);
    this.draw_land(land);
    this.draw_sling();
    for t in this.things { if t.kind != "floor" { this.draw_thing(t, land); } }
    for g in this.still { for t in g.things { this.draw_thing(t, land); } }
    if this.phase == "aim" && !this.talking() { this.dots(); }
    this.over();
    this.draw_talk();
}

fn draw_thing(t, land) {
    let x = t.x;
    let y = -t.y;
    if t.rope != () && t.rope != 0 {
        if t.balloon == true { let up = y + 2.4; solid_ball(#{ x: x, y: up, z: 0.1, w: 1.5, h: 1.75, d: 1.5, color: "balloon", look: "jelly" }); rod(x, y + 0.5, 0.0, x, up - 0.8, 0.0, 0.06, "light", "plain"); }
        else { for side in if t.w > 3.0 { [-0.4, 0.4] } else { [0.0] } { rod(x + side * t.w, y + t.h / 2.0, 0.0, x, t.rope, 0.0, 0.14, "band", "plain"); } }
    }
    switch t.kind {
        "rock" => { solid_block(#{ x: x, y: y, z: -0.6, w: t.w, h: t.h, d: 4.0, round: 0.12, color: land.rock, look: "rock" }); solid_block(#{ x: x, y: y + t.h / 2 - 0.1, z: -0.6, w: t.w + 0.15, h: 0.26, d: 4.15, round: 0.06, color: land.ground, look: land.look }); }
        "slope" => solid_block(#{ x: x, y: y, z: -0.4, w: t.w, h: t.h, d: 3.4, round: 0.05, roll: t.angle, color: land.rock, look: "rock" }),
        "hull" => {
            solid_block(#{ x: x, y: y, z: -0.4, w: t.w, h: t.h, d: 4.0, round: 0.2, color: "dark", look: "wood" });
            solid_block(#{ x: x, y: y + t.h / 2 - 0.2, z: -0.4, w: t.w + 0.7, h: 0.4, d: 4.4, round: 0.1, color: "sail", look: "plain" });
            for side in [-1, 1] { solid_block(#{ x: x + side * (t.w / 2 + 0.5), y: y + 0.5, z: -0.4, w: 0.8, h: t.h + 0.6, d: 2.6, round: 0.2, roll: side * 28, color: "dark", look: "wood" }); }
            for k in 0..4 { solid_can(#{ x: x - t.w * 0.36 + k * t.w * 0.24, y: y + 0.1, z: 1.65, w: 0.7, h: 0.12, tilt: 90, color: "star", look: "glow" }); }
        }
        "pad" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: 2.4, round: 0.3, color: "jelly", look: "jelly" }),
        "mill" => {
            solid_block(#{ x: x, y: y, z: 0.0, w: t.w, h: t.h, d: 0.4, round: 0.05, roll: t.angle, color: "wood", look: "wood", seed: 3 });
            let a = t.angle.to_radians();
            for side in [-1, 1] { solid_block(#{ x: x + cos(a) * side * t.w * 0.3 + sin(a) * 0.25, y: y - sin(a) * side * t.w * 0.3 + cos(a) * 0.25, z: 0.0, w: t.w * 0.36, h: 1.0, d: 0.12, roll: t.angle, color: "sail", look: "plain" }); }
            solid_can(#{ x: x, y: y, z: 0.35, w: 0.9, h: 0.4, tilt: 90, round: 0.1, color: "star" });
            solid_can(#{ x: x, y: y / 2.0, z: -1.6, w: 3.0, h: y, top: 0.55, color: land.stone, look: "stone" });
            solid_can(#{ x: x, y: y + 0.9, z: -1.6, w: 2.4, h: 1.8, top: 0, color: "roof" });
        }
        "stone" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: if t.w > t.h * 2 { 2.0 } else { 1.6 }, round: 0.06, roll: t.angle, color: mix(land.stone, "ink", t.look * 0.06), look: "stone", seed: t.id }),
        "wood" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: if t.w > t.h * 2 { 2.0 } else { 1.1 }, round: 0.05, roll: t.angle, color: mix(land.wood, "dark", t.look * 0.14), look: "wood", seed: t.id }),
        "ice" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: if t.w > t.h * 2 { 2.0 } else { 1.3 }, round: 0.1, roll: t.angle, color: fade("ice", 0.72) }),
        "jelly" => solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: 1.6, round: 0.25, roll: t.angle, color: "jelly", look: "jelly" }),
        "fizz" => {
            solid_block(#{ x: x, y: y, z: 0, w: t.w, h: t.h, d: 1.3, round: 0.08, roll: t.angle, color: if t.lit != () { "star" } else { "fizz" } });
            let a = t.angle.to_radians();
            solid_star(#{ x: x, y: y, z: 0.68, w: 0.9, h: 0.9, d: 0.14, roll: t.angle, color: "star", look: "glow" });
            for side in [-0.52, 0.52] { solid_block(#{ x: x + sin(a) * side, y: y + cos(a) * side, z: 0, w: t.w + 0.08, h: 0.14, d: 1.38, roll: t.angle, color: "light" }); }
        }
        "barrel" => { solid_can(#{ x: x, y: y, z: 0, w: 1.3, h: 1.7, tilt: 90, roll: 0, round: 0.12, color: "barrel", look: "wood", seed: t.id }); for z in [-0.5, 0.5] { solid_can(#{ x: x, y: y, z: z, w: 1.37, h: 0.16, tilt: 90, color: "steel" }); } let a = t.angle.to_radians(); solid_block(#{ x: x, y: y, z: 0.87, w: 0.9, h: 0.16, d: 0.06, roll: t.angle, color: "steel" }); }
        "foe" => {
            let s = t.w * 1.06;
            let wears = switch t.who { "king" => ["crown", "cape"], "helm" => if t.hp > 1 { ["helmet"] } else { [] }, _ => [] };
            solid_goo(#{ name: "foe" + t.id, x: x, y: y - t.w / 2, z: 0.1, w: s, h: s, color: if t.who == "king" { "king" } else { "foe" }, turn: -18, foot: if t.balloon == true { 0 } else { 1 }, mood: if this.phase == "lost" { "joy" } else if this.phase == "fly" { "surprised" } else { "angry" }, eyes: "slits", wears: wears });
        }
        "shot" => {
            // (For a moment it's still on its way from where it was pulled to)
            let part = limit(t.age / 0.08, 0.0, 1.0);
            this.draw_shot(t.ammo, t.from[0] + (x - t.from[0]) * part, -t.from[1] + (y + t.from[1]) * part, t.w, t.angle, "s" + t.id);
        }
        _ => {}
    }
}

fn draw_shot(ammo, x, y, size, angle, name) {
    switch ammo {
        0 => solid_goo(#{ name: name, x: x, y: y - size / 2, z: 0.1, w: size, h: size, color: "hero", turn: 40, foot: 0, mood: "joy" }),
        1 => { solid_ball(#{ x: x, y: y, z: 0.1, size: size * 0.8, color: "spike", look: "jelly" }); for k in 0..8 { let a = (k * 45.0 + angle).to_radians(); solid_can(#{ x: x + sin(a) * size * 0.44, y: y + cos(a) * size * 0.44, z: 0.1, w: size * 0.24, h: size * 0.3, top: 0, roll: k * 45.0 + angle, color: "spike" }); } }
        2 => solid_ball(#{ x: x, y: y, z: 0.1, size: size, roll: angle, color: "boulder", look: "stone", seed: 5 }),
        3 => solid_goo(#{ name: name, x: x, y: y - size / 2, z: 0.1, w: size, h: size, color: "trio", turn: 40, foot: 0, mood: "joy", eyes: "one" }),
        _ => solid_goo(#{ name: name, x: x, y: y - size / 2, z: 0.1, w: size, h: size, color: "bouncy", turn: 40, foot: 0, mood: "surprised", marks: "stripes", mark: "light" })
    }
}

/* The land around it */

fn draw_land(land) {
    let n = this.where;
    solid_block(#{ x: 10, y: -4.6, z: 0, w: 260, h: 6.0, d: 110, color: land.sea, look: land.sea_look, flow: this.time * 0.3 });
    for f in this.floors { let a = max(f[0], -40.0); let b = min(f[1], 70.0); solid_block(#{ x: (a + b) / 2.0, y: -0.35, z: -6, w: b - a, h: 0.7, d: 18, round: 0.1, color: land.ground, look: land.look }); solid_block(#{ x: (a + b) / 2.0, y: -2.3, z: -6.2, w: b - a - 0.3, h: 3.4, d: 18, color: land.rock, look: "rock" }); }
    if model("land" + n) {
        for i in 0..11 {
            let x = -46 + i * 11.5;
            let h = 9.0 + luck(i + n * 20) * 13.0;
            let z = -26.0 - (i % 3) * 7.0;
            let color = if i % 2 == 0 { land.hill } else { land.away };
            switch n {
                0 => solid_ball(#{ x: x, y: -2.0, z: z, w: 24, h: h * 1.7, d: 14, color: color, look: "grass" }),
                // (Mesas, worn into ledges of lighter and darker stone, with broken pieces at the foot)
                1 => {
                    let wide = 9.0 + luck(i) * 7.0; let up = -1.0; let k = 0;
                    while up < h * 0.95 { let tall = 1.6 + luck(i * 7 + k) * 2.2; let w = wide * (1.12 - 0.05 * k - (k % 3) * 0.035); solid_can(#{ x: x + (luck(i + k * 3) - 0.5) * 0.7, y: up + tall / 2.0, z: z, w: w, d: w * 0.8, h: tall + 0.2, top: 0.94, round: 0.35, color: mix(color, ["rock1", "rock2", "rock3"][k % 3], 0.55) }); up += tall; k += 1; }
                    for k in 0..3 { let w = 2.6 + luck(i + k * 5) * 2.4; solid_can(#{ x: x + (k - 1) * wide * 0.62, y: w * 0.28 - 0.6, z: z + wide * 0.42, w: w * 1.6, h: w, top: 0.6, round: 0.6, turn: k * 50, color: mix(color, "rock2", 0.4) }); }
                }
                // (Each peak has shoulders of its own, and snow that runs down its ridges)
                2 => {
                    for k in 0..6 {
                        let a = k * 1.2566 + luck(i) * 6.0; let far = if k == 0 { 0.0 } else { 5.4 + luck(i + k * 2) * 2.4 };
                        let tall = if k == 0 { h * 1.4 } else { h * (0.6 + luck(i * 3 + k) * 0.45) }; let wide = if k == 0 { 20.0 } else { 10.0 + luck(i + k) * 6.0 }; let turn = luck(i * 5 + k) * 60.0;
                        let px = x + sin(a) * far; let pz = z + cos(a) * far * 0.7; let snow = 0.42 + luck(i + k) * 0.12;
                        solid_can(#{ x: px, y: tall / 2.0 - 1.0, z: pz, w: wide, h: tall, top: 0, sides: 6, turn: turn, color: color });
                        solid_can(#{ x: px, y: tall * (1.0 - snow / 2.0) - 1.0, z: pz, w: wide * snow * 1.05, h: tall * snow, top: 0, sides: 6, turn: turn, color: "light" });
                    }
                }
                _ => { solid_block(#{ x: x, y: h * 0.7, z: z, w: 5.4, h: h * 1.6, d: 5, color: color, look: "stone" }); solid_can(#{ x: x, y: h * 1.5 + 2.4, z: z, w: 7.6, h: 5, top: 0, color: "roof" }); solid_block(#{ x: x + 5.7, y: h * 0.45, z: z, w: 7, h: h, d: 3, color: color, look: "stone" }); for k in 0..2 { solid_block(#{ x: x - 0.9 + k * 1.8, y: h * (0.8 + k * 0.3), z: z + 2.6, w: 0.9, h: 1.6, d: 0.1, round: 0.1, color: "window", look: "glow" }); } }
            }
        }
        end_model();
    }
    solid_model("land" + n, #{ x: 0, y: 0, z: 0 });
    // What grows on it, where there's ground
    for i in 0..13 {
        let x = -12.0 + i * 4.3 + luck(i) * 2.0;
        let z = -7.0 - luck(i + 5) * 6.0;
        let over = false;
        for f in this.floors { if x > f[0] + 1.5 && x < f[1] - 1.5 { over = true; } }
        if !over { continue; }
        let h = 4.0 + luck(i + 9) * 3.0;
        switch n {
            0 => solid_tree(#{ x: x, y: -0.05, z: z, w: h * 0.7, h: h, color: "leaves", trunk: "trunk", seed: i }),
            1 => { solid_can(#{ x: x, y: h * 0.35, z: z, w: 0.9, h: h * 0.7, round: 0.4, color: "cactus" }); if i % 2 == 0 { solid_can(#{ x: x + 0.9, y: h * 0.42, z: z, w: 0.5, h: 1.3, round: 0.24, color: "cactus" }); solid_can(#{ x: x + 0.5, y: h * 0.3, z: z, w: 0.45, h: 1.0, roll: 90, round: 0.2, color: "cactus" }); } }
            2 => solid_tree(#{ x: x, y: -0.05, z: z, w: h * 0.62, h: h * 1.2, color: "pine", trunk: "trunk", seed: i, kind: "pine" }),
            _ => { solid_can(#{ x: x, y: h * 0.3, z: z, w: 1.0, h: h * 0.6, top: 0, roll: (i % 3 - 1) * 14, color: "crystal", look: "glow" }); solid_can(#{ x: x + 0.7, y: h * 0.16, z: z, w: 0.8, h: h * 0.34, top: 0, roll: 20, color: "crystal" }); }
        }
    }
}

// Where a pulled shot sits: back from the sling, the way it's pulled, and never in the ground
fn held_at() {
    let a = this.angle.to_radians();
    let far = 0.3 + if this.tug != () { this.held * min(full_pull() * this.cam[2], 4.8) } else { this.power * 1.6 };
    let down = sin(a) * far;
    if down > 3.2 { far *= 3.2 / down; }
    [-cos(a) * far, sling_y() - sin(a) * far]
}

fn rod(x1, y1, z1, x2, y2, z2, wide, color, look) {
    let long = distance(x1, y1, x2, y2);
    if long < 0.02 { return; }
    solid_block(#{ x: (x1 + x2) / 2.0, y: (y1 + y2) / 2.0, z: (z1 + z2) / 2.0, w: wide, h: long + wide * 0.5, d: wide, round: wide * 0.2, roll: atan(x2 - x1, y2 - y1).to_degrees(), color: color, look: look });
}

fn draw_sling() {
    let up = sling_y();
    if model("sling") {
        rod(0, 0.0, 0.0, 0, 2.5, 0.0, 0.62, "dark", "wood");
        for z in [-0.8, 0.8] { rod(0, 2.3, z * 0.4, 0.1, up + 0.65, z, 0.4, "dark", "wood"); solid_ball(#{ x: 0.12, y: up + 0.8, z: z, size: 0.56, color: "star" }); }
        solid_block(#{ x: 0, y: 2.4, z: 0, w: 0.75, h: 0.6, d: 1.3, round: 0.1, color: "wood", look: "wood" });
        for i in 0..5 { solid_ball(#{ x: -1.0 + i * 0.5, y: 0.0, z: 0.5 - (i % 2) * 0.7, size: 0.7, color: "boulder", look: "stone" }); }
        end_model();
    }
    solid_model("sling", #{ x: 0, y: 0, z: 0 });
    if this.phase == "aim" && this.left_over() > 0 {
        let h = this.held_at();
        let size = sizes()[this.chosen];
        rod(0.1, up + 0.4, -0.8, h[0] - size * 0.2, h[1], -0.3, 0.17, "band", "plain");
        this.draw_shot(this.chosen, h[0], h[1], size, 0.0, "held" + this.shots);
        rod(0.1, up + 0.4, 0.8, h[0] - size * 0.2, h[1], 0.6, 0.17, "band", "plain");
    } else { rod(0.1, up + 0.4, 0.8, 0.1, up - 0.6, 0.0, 0.17, "band", "plain"); rod(0.1, up + 0.4, -0.8, 0.1, up - 0.6, 0.0, 0.17, "band", "plain"); }
    // Those that wait their turn
    let n = 0;
    for i in 0..5 { for k in 0..this.ammo[i] - (if this.phase == "aim" && i == this.chosen { 1 } else { 0 }) { if n < 5 { this.draw_shot(i, 1.7 + n * 1.05, 0.5, 0.9, 0.0, "w" + i + "-" + k); } n += 1; } }
}

// The way it will go, as far as there's anything to hit
fn dots() {
    if !this.can_pull() { return; }
    let a = this.angle.to_radians();
    let v = this.speed();
    let size = this.cam[2] * 0.017;
    let gap = this.cam[2] * 0.052 / v;
    let i = 1;
    let t = gap;
    while i < 40 {
        let x = cos(a) * v * t;
        let y = sling_y() + sin(a) * v * t - 7.0 * t * t;
        if y < 0.1 || x > this.far + 2.0 { break; }
        solid_ball(#{ x: x, y: y, z: 1.4, size: size * max(1.0 - i * 0.015, 0.5), color: "dot", look: "glow" });
        // (Closer together in time as it goes faster, so they're evenly spread)
        let vy = sin(a) * v - 14.0 * t;
        t += this.cam[2] * 0.052 / max(distance(0, 0, cos(a) * v, vy), 2.0);
        i += 1;
    }
}

fn icon(i, x, y, s) {
    switch i {
        0 => goo(#{ name: "button", x: x, y: y, size: s, color: "hero", mood: "happy" }),
        1 => { for k in 0..8 { let a = k * 0.7854; line(x + s / 2, y + s / 2, x + s / 2 + sin(a) * s * 0.48, y + s / 2 + cos(a) * s * 0.48, s * 0.13, "spike"); } oval(x + s * 0.14, y + s * 0.14, s * 0.72, s * 0.72, "spike"); }
        2 => { oval(x, y, s, s, "boulder"); plain_oval(x + s * 0.25, y + s * 0.3, s * 0.2, s * 0.16, fade("ink", 0.3)); plain_oval(x + s * 0.55, y + s * 0.55, s * 0.24, s * 0.18, fade("ink", 0.3)); }
        3 => for k in 0..3 { goo(#{ name: "trio" + k, x: x + [0.24, 0.0, 0.48][k] * s, y: y + [0.0, 0.45, 0.45][k] * s, size: s * 0.54, color: "trio", eyes: "one", mood: "happy" }); },
        _ => { goo(#{ name: "bouncy", x: x + s * 0.06, y: y - s * 0.06, size: s * 0.88, color: "bouncy", mood: "surprised" }); for k in 0..2 { line(x + s * 0.2, y + s * (0.9 + k * 0.14), x + s * 0.8, y + s * (0.9 + k * 0.14), s * 0.07, "light"); } }
    }
}

fn over() {
    if this.phase == "won" || this.phase == "lost" {
        if this.wait > 0.0 || this.talking() { return; }
        let won = this.phase == "won";
        let card = #{ title: if won { if demo() { "The castle is taken!" } else { "The castle is yours!" } } else { "Out of shots" }, good: won, goo: "hero" };
        if won { card.stars = this.earned(); } else { card.says = if this.losses >= 2 { "Go on from here, or start with more" } else if this.foes == 1 { "Only one red goo left!" } else { "Only " + this.foes + " red goos left" }; }
        draw_card(card, this.buttons());
        return;
    }
    if this.talking() { return; }
    badge("Stage " + this.stage, 0.03, 0.03, 0.3);
    star_badge(min(this.left_over(), 3), 0.71, 0.03, 0.26);
    rect(0.03, 0.13, 0.2, 0.085, 0.042, "shade"); goo(#{ name: "left", x: 0.042, y: 0.138, size: 0.066, color: "foe", eyes: "slits", mood: "angry", loose: 0.3 }); text("" + this.foes, 0.165, 0.174, 0.052, "light");
    for b in this.spots() {
        if b.id.len() == 2 && b.id.starts_with("a") {
            let i = parse_int(b.id.sub_string(1));
            rect(b.x, b.y, b.w, b.h, 0.045, if this.chosen == i { "chosen" } else { "shade" });
            rect(b.x + 0.01, b.y + 0.01, b.w - 0.02, b.h - 0.02, 0.038, "button");
            icon(i, b.x + 0.022, b.y + 0.025, 0.1);
            text("" + this.ammo[i], b.x + b.w - 0.045, b.y + 0.078, 0.07, "light");
            continue;
        }
        let mx = b.x + b.w / 2.0; let my = b.y + b.h / 2.0;
        switch b.id {
            "again" => draw_button(b, "Try again"),
            "map" => draw_map_button(b),
            _ => {
                rect(b.x, b.y, b.w, b.h, 0.055, "shade");
                if b.id == "sling" { line(mx, my + 0.032, mx, my + 0.006, 0.013, "light"); for side in [-1, 1] { line(mx, my + 0.006, mx + side * 0.024, my - 0.03, 0.013, "light"); } line(mx - 0.024, my - 0.026, mx + 0.024, my - 0.026, 0.006, "star"); }
                else { line(mx - 0.026, my, mx + 0.026, my, 0.013, "light"); if b.id == "in" { line(mx, my - 0.026, mx, my + 0.026, 0.013, "light"); } }
            }
        }
    }
    if this.phase == "aim" && this.tug == () {
        if this.stage == 1 && this.shots == 0 { hint("Pull back the goo, and let go", 0.6); }
        else if this.stage < 5 && this.goal == this.cam && !this.can_pull() { hint("Tap the sling to go back to it", 1.13); }
    }
}

/* ---- The map ---- */

fn draw_map() {
    let land = content("lands")[this.page];
    plain_rect(-2.0, -1.0, 5.0, 4.0, land.map);
    for i in 0..9 {
        let hx = [-0.1, 0.62, 0.1, 0.8, -0.14, 0.7, 0.3, 0.72, 0.06][i];
        let hy = [0.26, 0.24, 0.62, 0.62, 0.92, 0.98, 1.24, 1.3, 1.32][i];
        plain_oval(hx, hy, 0.42, 0.16, fade(land.hill, 0.6));
    }
    for i in 0..8 {
        let x = [0.03, 0.88, 0.4, 0.05, 0.88, 0.5, 0.33, 0.9][i];
        let y = [0.42, 0.4, 0.6, 0.78, 0.86, 0.9, 1.1, 1.16][i];
        switch this.page {
            0 => { plain_rect(x + 0.028, y + 0.06, 0.014, 0.04, "trunk"); oval(x, y, 0.07, 0.07, "leaves"); }
            1 => { rect(x + 0.02, y, 0.03, 0.1, 0.015, "cactus"); rect(x, y + 0.03, 0.03, 0.02, 0.01, "cactus"); }
            2 => { plain_rect(x + 0.028, y + 0.07, 0.014, 0.03, "trunk"); triangle(x, y - 0.02, 0.07, 0.1, "pine"); }
            _ => { triangle(x, y, 0.045, 0.1, "crystal"); triangle(x + 0.035, y + 0.04, 0.035, 0.06, "crystal"); }
        }
    }
    text(land.name, 0.5, 0.09, fits(land.name, 0.62, 0.066), "light");
    let map = this.map();
    draw_map_stars(map, 0.34, 0.145);
    draw_map_path(map);
    for b in this.page_spots() { rect(b.x, b.y, b.w, b.h, 0.05, "button"); sign("arrow", b.x + 0.03, b.y + 0.03, 0.07, 0.07, "light", if b.id == "back" { 180 } else { 0 }); }
}
