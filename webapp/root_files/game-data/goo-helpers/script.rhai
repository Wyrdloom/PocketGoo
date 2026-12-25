// Goo Helpers. Little goos walk wherever their feet go, and the player gives some of them jobs. The ground is 52 rows of 50
// squares: 0 is sky, -1 a cave, 1 soil, 2 stone, and 4 (or -2 in a cave) a goo that's being a bridge. A goo stands in the
// square above the ground, its foot at x and y, and moves a square at a time, `pace` times a second: `px` and `py` are where it
// was, so it's drawn on its way.
//
// A level has a door and a home [x, y], `count` goos of which `need` have to get home, `jobs`, and its `ground` as boxes:
// ["#" soil, "s" stone, "." cave, "o" sky, "/" a slope up to the right, "\\" down to the right, x, y, w, h]. `solid` starts it as all
// soil. It can have `gloom` and `wind` [x, y, w, h], `lamps` [x, y], a `button` [x, y], and the `gate` it opens [x, y, w, h].
// `answer` is one way to win it, for the tests: [job, x, y] gives a job to a goo that's there, ["free", x, y] lets one go, and
// ["home", n] waits until that many are home.

fn start(puzzle) {
    let game = #{ stage: first_level(), stars: [], phase: "ready", map: [], page: [], land: 0, open: false, goos: [], stays: #{ stop: [], spring: [], cushion: [], ladder: [] }, left: #{}, job: "", t: 0, part: 0.0, out: 0, home: 0, last: 0, gone: 0, quiet: 0, opened: false, log: [], snaps: [], shows: [], fast: false, still: false, aim: (), cursor: (), wait: 0.0, talk: [], said: 0, told: [] };
    game.begin();
    game.tell("land0");
    game
}

fn cols() { 50 }
fn rows() { 52 }
fn size() { 0.02 }
fn top() { 0.115 }
fn kinds() { ["bridge", "munch", "dig", "stop", "cushion", "ladder", "leaf", "spring"] }
fn title(job) { switch job { "bridge" => "Bridge", "munch" => "Muncher", "dig" => "Digger", "stop" => "Stopper", "cushion" => "Cushion", "ladder" => "Ladder", "leaf" => "Leaf", _ => "Springy" } }
fn does(job) { switch job { "bridge" => "Stretches over the next gap", "munch" => "Eats through the next wall", "dig" => "Digs straight down, here", "stop" => "Turns the others back, here", "cushion" => "Puffs up under its next long fall", "ladder" => "Sticks to the next wall to climb", "leaf" => "Floats down from any height", _ => "Bounces the others up, here" } }

/* ---- Setting a level up ---- */

fn begin() {
    let plan = make_level(this.stage);
    this.plan = plan;
    this.map = lay_out(plan);
    this.goos = []; this.left = plan.jobs; this.log = []; this.snaps = []; this.shows = [];
    this.stays = #{ stop: [], spring: [], cushion: [], ladder: [] };
    this.t = 0; this.part = 0.0; this.out = 0; this.home = 0; this.last = 0; this.gone = 0; this.quiet = 0; this.wait = 0.0;
    this.opened = false; this.fast = false; this.still = false; this.aim = (); this.cursor = (); this.open = false; this.page = [];
    this.phase = "ready";
    this.job = "";
    for job in kinds() { if this.job == "" && plan.jobs[job] != () { this.job = job; } }
}

fn lay_out(plan) {
    let all = table(rows(), cols(), if plan.solid == true { 1 } else { 0 });
    for b in plan.ground {
        let kind = b[0];
        let x0 = max(b[1], 0);
        let x1 = min(b[1] + b[3], cols());
        let y1 = min(b[2] + b[4], rows());
        let v = switch kind { "s" => 2, "." => -1, "o" => 0, _ => 1 };
        for x in x0..x1 {
            // (A slope starts lower down at one of its ends)
            let from = switch kind { "/" => b[2] + (b[3] - 1 - (x - b[1])) * b[4] / b[3], "\\" => b[2] + (x - b[1]) * b[4] / b[3], _ => b[2] };
            for y in max(from, 0)..y1 { all[y][x] = v; }
        }
    }
    if plan.gate != () { let g = plan.gate; for y in g[1]..g[1] + g[3] { for x in g[0]..g[0] + g[2] { all[y][x] = 2; } } }
    all
}

// How many have to get home for one, two, and three stars
fn marks() { let p = this.plan; let all = p.count - (p.spare ?? 0); [p.need, (p.need + all + 1) / 2, all] }
fn earned() { let m = this.marks(); if this.home >= m[2] { 3 } else if this.home >= m[1] { 2 } else if this.home >= m[0] { 1 } else { 0 } }
fn lands() { content("lands") }
fn by_hand() { content("levels").len() }
fn look() { lands()[this.plan.land] }

// A made level: three floors, one over the other, that the way home zigzags down. On each, one or two of these are in the way,
// and each needs one goo's job: a pit of gloom, soft soil, or a tower of stone. From one floor to the next it's a long fall
// (for a cushion), or two short ones with a ledge between. Somebody who comes along just after gets the next job.
fn make(plan) {
    let ground = [];
    let gloom = [];
    let lamps = [];
    let jobs = #{};
    let answer = [];
    let floors = [15, 30, 45];
    let ledges = [];
    let slots = shuffled([0, 1, 2, 3, 4, 5]).extract(0, plan.obstacles);
    let last = "";
    for f in 0..3 {
        let floor = floors[f];
        let way = if f == 1 { -1 } else { 1 };
        ground.push([".", 2, floor - 9, 46, 9]);
        lamps.push([[12, 36, 14][f], floor - 7]); lamps.push([[34, 14, 32][f], floor - 7]);
        for side in 0..2 {
            if !slots.contains(f * 2 + side) { continue; }
            // How far along the way it starts, counted from the end they come from
            let from = [13, 28][side] + random(3);
            let kind = ["bridge", "munch", "ladder"][random(3)];
            if kind == last { kind = if kind == "bridge" { "munch" } else { "bridge" }; }
            last = kind;
            let wide = switch kind { "bridge" => plan.wide, "munch" => 3 + random(5), _ => 2 + random(2) };
            let x = if way > 0 { from } else { 50 - from - wide };
            switch kind {
                "bridge" => { ground.push([".", x, floor, wide, 5]); gloom.push([x, floor + 2, wide, 3]); }
                "munch" => ground.push(["#", x, floor - 9, wide, 9]),
                _ => ground.push(["s", x, floor - 6, wide, 6])
            }
            answer.push([kind, if way > 0 { from - 7 } else { 49 - from + 7 }, floor - 1, way]);
            jobs[kind] = (jobs[kind] ?? 0) + 1;
        }
        if f == 2 { continue; }
        let long = plan.falls && (f == 0 || random(2) == 0);
        let x = if way > 0 { 42 } else { 2 };
        ground.push([".", x, floor, 6, 6]);
        if long { answer.push(["cushion", if way > 0 { 40 } else { 9 }, floor - 1, way]); jobs.cushion = (jobs.cushion ?? 0) + 1; }
        else { ledges.push(["#", if way > 0 { 42 } else { 5 }, floor + 7, 3, 2]); }
    }
    // (After the floors, so that the cave below doesn't take them away)
    ground += ledges;
    if plan.spare { for job in ["bridge", "munch", "ladder", "cushion", "stop", "leaf"] { if random(3) == 0 { jobs[job] = (jobs[job] ?? 0) + 1; } } }
    let made = #{ name: ["Deep", "Winding", "Quiet", "Crooked", "Echoing", "Hidden", "Sleepy", "Twisty"][random(8)] + " " + ["Hollow", "Halls", "Burrow", "Stairs", "Cellar", "Tunnels", "Den", "Way"][random(8)], land: parse_int(plan.land), solid: true, door: [4, 8], way: 1, home: [44, 44], count: plan.count, need: (plan.count * (0.6 + 0.15 * plan.hard)).to_int(), every: 9, jobs: jobs, ground: ground, gloom: gloom, lamps: lamps, answer: answer };
    // Half of them the other way round
    if random(2) == 0 {
        made.way = -1; made.door[0] = 45; made.home[0] = 5;
        for i in 0..made.ground.len() { made.ground[i][1] = 50 - made.ground[i][1] - made.ground[i][3]; }
        for i in 0..made.gloom.len() { made.gloom[i][0] = 50 - made.gloom[i][0] - made.gloom[i][2]; }
        for i in 0..made.lamps.len() { made.lamps[i][0] = 49 - made.lamps[i][0]; }
        for i in 0..made.answer.len() { made.answer[i][1] = 49 - made.answer[i][1]; made.answer[i][3] = -made.answer[i][3]; }
    }
    made
}

/* ---- The goos, a square at a time ---- */

fn hard(x, y) { let v = this.map[y][x]; v > 0 || v < -1 }
// Every change to the ground is written down, so going back a few seconds can undo it
fn put(x, y, v) { this.log.push([x, y, this.map[y][x]]); this.map[y][x] = v; }

fn tick() {
    this.t += 1;
    if this.t % 28 == 1 { this.remember(); }
    let plan = this.plan;
    if this.out < plan.count && (this.t - 3) % plan.every == 0 {
        this.out += 1;
        this.goos.push(#{ id: this.out, x: plan.door[0], y: plan.door[1], px: plan.door[0], py: plan.door[1], d: plan.way ?? 1, s: "fall", n: 0, fell: 0, leaf: false, want: "" });
        sound("drop");
    }
    let done = [];
    let walking = 0;
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        g.px = g.x; g.py = g.y;
        switch g.s {
            "walk" => g = this.walk(g),
            "fall" => g = this.fall(g),
            "climb" => { g.y -= 2; if g.y <= g.n { g.y = g.n; g.x += g.d; g.s = "walk"; } }
            "fly" => g = this.fly(g),
            "dig" => g = this.dig(g),
            "munch" => g = this.munch(g),
            _ => { this.goos[i] = g; continue; }
        }
        walking += 1;
        g = this.meets(g);
        if g.s == "gone" || g.s == "home" { done.push(i); }
        this.goos[i] = g;
    }
    done.reverse();
    for i in done { this.goos.remove(i); }
    walking -= done.len();

    if this.out == plan.count && walking == 0 {
        if this.goos.len() == 0 { this.finish(); return; }
        // Those being bridges and the like let go by themselves, one after another, when nobody needs them any more
        this.quiet += 1;
        if this.quiet > 5 { this.quiet = 0; this.let_go(this.next_free()); }
    } else { this.quiet = 0; }
    // (Enough are home, and whoever's left has no way there)
    if this.out == plan.count && this.home >= plan.need && (this.home >= this.marks()[2] || this.t - this.last > 330) { this.finish(); return; }
    if this.home + this.goos.len() + plan.count - this.out < plan.need { this.wait += 0.2; if this.wait > 1.6 { this.finish(); } }
}

fn next_free() {
    // (Stoppers first, since they need the others. Springy ones last, since nobody can bounce them up)
    let best = 0;
    let least = ();
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        let turn = g.since + switch g.s { "stop" => -100000, "spring" => 100000, _ => 0 };
        if least == () || turn < least { least = turn; best = i; }
    }
    best
}

fn walk(g) {
    if !this.hard(g.x, g.y + 1) || (g.leaf && this.in_wind(g)) { g.s = "fall"; g.fell = 0; return this.fall(g); }
    let x = g.x + g.d;
    if x < 1 || x > cols() - 2 { g.d = -g.d; return g; }
    for s in this.stays.stop { let far = (s[0] - g.x) * g.d; if far > 0 && far < 3 && abs(s[1] - g.y) < 3 { g.d = -g.d; return g; } }
    if this.hard(x, g.y) {
        if !this.hard(x, g.y - 1) { g.x = x; g.y -= 1; } else if !this.hard(x, g.y - 2) { g.x = x; g.y -= 2; } else { return this.at_wall(g); }
    } else if this.hard(x, g.y + 1) { g.x = x; }
    else if this.hard(x, g.y + 2) { g.x = x; g.y += 1; }
    else if this.hard(x, g.y + 3) { g.x = x; g.y += 2; }
    else if g.want == "bridge" { return this.stretch(g); }
    else { g.x = x; g.s = "fall"; g.fell = 0; }
    for s in this.stays.spring { if s[0] == g.x && abs(s[1] - g.y) < 2 { g.s = "fly"; g.n = 0; g.d = s[2]; sound("spring"); } }
    g
}

fn at_wall(g) {
    if g.want == "ladder" { return this.stick(g); }
    if g.want == "munch" { g.want = ""; if this.map[g.y][g.x + g.d] != 1 { return this.cant(g, "munch", "Too hard!"); } g.s = "munch"; g.n = 0; return g; }
    for l in this.stays.ladder { if l[2] == g.d && abs(l[0] - g.x) < 2 && g.y <= l[1] + 1 && g.y > l[3] { g.s = "climb"; g.n = l[3]; return g; } }
    g.d = -g.d;
    g
}

// It keeps its place, and the job goes back to be given again
fn cant(g, job, why) {
    this.left[job] += 1;
    g.want = ""; g.d = -g.d;
    let at = seen(g.x, g.y - 3);
    rise(why, limit(at[0], 0.12, 0.88), at[1], 0.042, "light");
    sound("no");
    g
}

fn stretch(g) {
    let first = g.x + g.d;
    for far in 2..17 {
        let x = g.x + g.d * far;
        if x < 1 || x > cols() - 2 { break; }
        for off in [0, 1, -1, 2, -2, 3, -3] {
            let y = g.y + off;
            if this.hard(x, y + 1) && !this.hard(x, y) && !this.hard(x, y - 1) && !this.in_gloom(x, y) {
                g.from = this.log.len();
                g.cells = [];
                for k in 1..far {
                    let at = [g.x + g.d * k, g.y + 1 + (off * k * 1.0 / far).round().to_int()];
                    let was = this.map[at[1]][at[0]];
                    if was == 0 || was == -1 { this.put(at[0], at[1], if was == 0 { 4 } else { -2 }); g.cells.push([at[0], at[1], was]); }
                }
                g.to = [x, y];
                return this.settle(g, "bridge");
            }
        }
        if this.hard(x, g.y) { break; }
    }
    // Nothing on the other side: it saves its job for later if it can drop down there, and turns round if it can't
    if this.safe_drop(first, g.y, g.leaf) { g.x = first; g.s = "fall"; g.fell = 0; return g; }
    this.cant(g, "bridge", "Too far!")
}

fn safe_drop(x, y, leaf) {
    let from = y;
    // (Somebody who's about to be a cushion is falling just ahead)
    for o in this.goos { if o.want == "cushion" && o.s == "fall" && abs(o.x - x) < 3 && o.y > y { return true; } }
    while y < rows() - 3 {
        if this.in_gloom(x, y) { return false; }
        for c in this.stays.cushion { if abs(c[0] - x) < 3 && c[1] == y { return true; } }
        if this.hard(x, y + 1) { return leaf || y - from <= setting("fall"); }
        y += 1;
    }
    false
}

fn stick(g) {
    let x = g.x + g.d;
    let y = g.y;
    while y > 1 && this.hard(x, y) && !this.hard(g.x, y) && g.y - y < 20 { y -= 1; }
    if this.hard(x, y) || this.hard(g.x, y) || g.y - y > 19 { return this.cant(g, "ladder", "Too tall!"); }
    g.to = [x, y];
    this.settle(g, "ladder")
}

fn settle(g, job) {
    g.s = job; g.want = ""; g.px = g.x; g.py = g.y; g.since = this.t;
    if this.stays[job] != () { this.stays[job].push(if job == "ladder" { [g.x, g.y, g.d, g.to[1]] } else { [g.x, g.y, g.d] }); }
    sound(job);
    g
}

fn fall(g) {
    for step in 0..if g.leaf { 1 } else { 3 } {
        if g.leaf && this.in_wind(g) {
            if !this.hard(g.x, g.y - 1) { g.y -= 1; }
            g.fell = 0;
            // (Up where the wind ends, it blows to the side)
            if !this.in_wind(g) || this.hard(g.x, g.y - 1) { let x = g.x + g.d; if x > 0 && x < cols() - 1 && !this.hard(x, g.y) { g.x = x; } }
            return g;
        }
        if this.hard(g.x, g.y + 1) { return this.land(g, false); }
        g.y += 1; g.fell += 1;
        for c in this.stays.cushion { if abs(c[0] - g.x) < 3 && c[1] == g.y { return this.land(g, true); } }
        if g.y > rows() - 3 { return g; }
    }
    g
}

fn land(g, soft) {
    let fell = g.fell;
    g.fell = 0;
    if g.want == "cushion" && fell > 6 && !soft { return this.settle(g, "cushion"); }
    if fell > setting("fall") && !soft && !g.leaf { return this.lose(g, "splat"); }
    if soft && fell > 3 { sound("puff"); }
    g.s = "walk";
    g
}

fn fly(g) {
    for i in 0..[4, 3, 2, 2, 1][g.n] { if g.y > 1 && !this.hard(g.x, g.y - 1) { g.y -= 1; } }
    let x = g.x + g.d;
    if x > 0 && x < cols() - 1 && !this.hard(x, g.y) { g.x = x; }
    g.n += 1;
    if g.n > 4 { g.s = "fall"; g.fell = 0; }
    g
}

fn dig(g) {
    g.n += 1;
    if g.n % 2 == 1 { return g; }
    let y = g.y + 1;
    let v = this.map[y][g.x];
    if !this.hard(g.x, y) { g.s = "fall"; g.fell = 0; return g; }
    if y > rows() - 2 || (v != 1 && v != 3) { sound("no"); g.s = "walk"; return g; }
    for x in g.x - 1..g.x + 2 { let v = this.map[y][x]; if v == 1 || v == 3 { this.put(x, y, -1); } }
    g.y = y;
    this.crumbs(g.x, y);
    g
}

fn munch(g) {
    g.n += 1;
    if g.n % 2 == 1 { return g; }
    if !this.hard(g.x, g.y + 1) { g.s = "fall"; g.fell = 0; return g; }
    let x = g.x + g.d;
    if x < 1 || x > cols() - 2 { g.s = "walk"; return g; }
    let more = false;
    for y in g.y - 2..g.y + 1 {
        if this.map[y][x] == 2 { sound("no"); g.s = "walk"; g.d = -g.d; return g; }
        if this.hard(x, y) || (x + g.d > 0 && x + g.d < cols() && this.map[y][x + g.d] == 1) { more = true; }
    }
    if !more { g.s = "walk"; return g; }
    for y in max(g.y - 3, 0)..g.y + 1 { let v = this.map[y][x]; if v == 1 || v == 3 { this.put(x, y, -1); } }
    g.x = x;
    this.crumbs(x + g.d, g.y - 1);
    g
}

fn crumbs(x, y) { let at = seen(x, y); burst(at[0], at[1], this.look().soil, 3); if this.t % 4 == 0 { sound("dig"); } }

fn within(box, x, y) { x >= box[0] && x < box[0] + box[2] && y >= box[1] && y < box[1] + box[3] }
fn in_gloom(x, y) { if this.plan.gloom == () { return false; } for p in this.plan.gloom { if within(p, x, y) { return true; } } false }
fn in_wind(g) { if this.plan.wind == () { return false; } for w in this.plan.wind { if within(w, g.x, g.y) { return true; } } false }

// What's where a goo has come to: home, gloom, or a button
fn meets(g) {
    if g.s == "gone" { return g; }
    let plan = this.plan;
    if abs(g.x - plan.home[0]) < 2 && abs(g.y - plan.home[1]) < 3 && g.s != "fly" {
        g.s = "home";
        this.home += 1; this.last = this.t;
        sound("home");
        this.show("home", g);
        return g;
    }
    if g.y > rows() - 3 || this.in_gloom(g.x, g.y) { return this.lose(g, "gloom"); }
    if !this.opened && plan.button != () && abs(g.x - plan.button[0]) < 2 && abs(g.y - plan.button[1]) < 2 {
        this.opened = true;
        sound("gate"); shake(0.25);
        let b = plan.gate;
        for y in b[1]..b[1] + b[3] { for x in b[0]..b[0] + b[2] { this.put(x, y, -1); let at = seen(x, y); if (x + y) % 3 == 0 { burst(at[0], at[1], this.look().stone, 2); } } }
    }
    g
}

fn lose(g, how) {
    this.gone += 1;
    g.s = "gone";
    this.show(how, g);
    sound(if how == "splat" { "splat" } else { "gloom" });
    let at = seen(g.x, g.y);
    burst(at[0], at[1], if how == "splat" { color_of(g.id) } else { "gloom" }, 14);
    g
}
fn show(kind, g) { if this.shows.len() > 11 { this.shows.remove(0); } this.shows.push(#{ kind: kind, x: g.x, y: g.y, id: g.id, age: 0.0 }); }

/* ---- Giving jobs, and letting go ---- */

fn staying(s) { s == "stop" || s == "bridge" || s == "ladder" || s == "cushion" || s == "spring" }
fn can(g, job) {
    if staying(g.s) || g.want == job { return false; }
    switch job {
        "leaf" => !g.leaf,
        "dig" => g.s == "walk" || g.s == "munch",
        // (On its way down, it turns to the side it was going)
        "stop" | "spring" => g.s == "walk",
        "munch" => g.s != "munch",
        _ => g.s != "dig" && g.s != "munch"
    }
}

fn give(i, job) {
    if (this.left[job] ?? 0) < 1 { sound("no"); return; }
    let g = this.goos[i];
    this.left[job] -= 1;
    if g.want != "" { this.left[g.want] += 1; g.want = ""; }
    let at = seen(g.x, g.y - 1);
    burst(at[0], at[1], "light", 8);
    switch job {
        "leaf" => { g.leaf = true; sound("leaf"); }
        "dig" => { g.s = "dig"; g.n = 0; sound("job"); }
        "stop" | "spring" => g = this.settle(g, job),
        _ => { if job == "munch" && g.s == "dig" { g.s = "munch"; g.n = 0; } else { g.want = job; } sound("job"); }
    }
    this.goos[i] = g;
}

// Whoever was a bridge, a ladder, a stopper, a cushion, or a springy one walks on, and the job can be given again
fn let_go(i) {
    let g = this.goos[i];
    let job = g.s;
    if this.left[job] == () { this.left[job] = 0; }
    this.left[job] += 1;
    if job == "bridge" { for c in g.cells { this.put(c[0], c[1], c[2]); } }
    if g.to != () { g.x = g.to[0]; g.y = g.to[1]; g.remove("to"); g.remove("cells"); g.remove("from"); }
    // (A stopper goes after those it turned back)
    if job == "stop" { g.d = -g.d; }
    g.remove("since");
    g.s = "walk";
    this.goos[i] = g;
    this.gather();
    sound("free");
}

// Where those who stay in one place are, so the others can tell quickly
fn gather() {
    this.stays = #{ stop: [], spring: [], cushion: [], ladder: [] };
    for g in this.goos { if this.stays[g.s] != () { this.stays[g.s].push(if g.s == "ladder" { [g.x, g.y, g.d, g.to[1]] } else { [g.x, g.y, g.d] }); } }
}

// Who a press at a place is for: the nearest who can do the chosen job, or else somebody nearby to let go
fn chosen(at) {
    let best = -1;
    let least = 0.1;
    let some = (this.left[this.job] ?? 0) > 0;
    let free = -1;
    let near = 0.06;
    for i in 0..this.goos.len() {
        let g = this.goos[i];
        let p = this.place(g);
        let far = distance(at[0], at[1], p[0], p[1] - 0.025);
        if staying(g.s) { far = this.far_from(g, at); if far < near { near = far; free = i; } }
        else if some && far < least && can(g, this.job) { least = far; best = i; }
    }
    if free >= 0 && (best < 0 || near < 0.02 && least > 0.05) { free } else { best }
}
// (A bridge or a ladder can be pressed anywhere along it)
fn far_from(g, at) {
    let a = seen(g.x, g.y);
    if g.to == () { return distance(at[0], at[1], a[0], a[1] - 0.02); }
    let b = seen(g.to[0], g.to[1]);
    let long = distance(a[0], a[1], b[0], b[1]);
    let part = limit(((at[0] - a[0]) * (b[0] - a[0]) + (at[1] - a[1]) * (b[1] - a[1])) / (long * long), 0.0, 1.0);
    distance(at[0], at[1], a[0] + (b[0] - a[0]) * part, a[1] + (b[1] - a[1]) * part)
}
fn use_at(at) {
    let i = this.chosen(at);
    if i < 0 { return false; }
    if staying(this.goos[i].s) { this.let_go(i); } else { this.give(i, this.job); }
    true
}

/* ---- Hints: each one shows one more of the jobs that get everybody home, in their order. They stay while the level is tried again ---- */

// The jobs of the way that's known, with how many are given at the same place, which way they walk where that matters, and
// what to wait for first
fn known_jobs() {
    let all = []; let after = ();
    for a in this.plan.answer ?? [] {
        if a[0] != "free" && !kinds().contains(a[0]) { after = a; continue; }
        let last = if all.len() > 0 { all[all.len() - 1] } else { () };
        if after == () && last != () && last.job == a[0] && last.x == a[1] && last.y == a[2] { all[all.len() - 1].many += 1; }
        else { all.push(#{ job: a[0], x: a[1], y: a[2], many: 1, way: if a.len() > 3 { a[3] } else { () }, after: after }); }
        after = ();
    }
    all
}
fn hint_pressed() {
    let all = this.known_jobs();
    if all.len() == 0 { return false; }
    this.hinted = ((this.hinted ?? 0) + 1) % (all.len() + 1);
    all.truncate(this.hinted); this.pointed = all;
    sound("job");
    "keep"
}
fn draw_hints() {
    let all = this.pointed ?? []; let shown = [];
    for i in 0..all.len() {
        let h = all[i]; let at = seen(h.x, h.y); let newest = i == all.len() - 1;
        let s = if newest { 0.094 + 0.006 * wave(1.4, 0) } else { 0.08 };
        let x = limit(at[0], 0.06, 0.94); let y = max(at[1] - 0.105, 0.17);
        // (Side by side where several belong together)
        for turn in 0..shown.len() { for p in shown { if abs(p[0] - x) < 0.105 && abs(p[1] - y) < 0.1 { x = p[0] + 0.115; } } }
        if x > 0.94 { x = limit(at[0], 0.06, 0.94); y += 0.2; }
        shown.push([x, y]);
        line(at[0], at[1] - 0.02, x, y, 0.012, "star"); plain_oval(at[0] - 0.014, at[1] - 0.034, 0.028, 0.028, "star");
        rect(x - s / 2.0, y - s / 2.0, s, s, 0.026, "star"); rect(x - s / 2.0 + 0.007, y - s / 2.0 + 0.007, s - 0.014, s - 0.014, 0.02, "tile");
        if h.job == "free" { text("Go!", x, y, 0.036, "light"); } else { draw_job(h.job, x, y, s * 0.66, "little0"); }
        // Which way whoever gets it is walking
        if h.way != () { let a = x + h.way * (s / 2.0 + 0.004); plain_oval(a - 0.021, y - 0.021, 0.042, 0.042, "star"); plain_sign("arrow", a - 0.013, y - 0.013, 0.026, 0.026, "ink", if h.way < 0 { 180 } else { 0 }); }
        plain_oval(x - s / 2.0 - 0.02, y - s / 2.0 - 0.014, 0.044, 0.044, "star"); text(i + 1, x - s / 2.0 + 0.002, y - s / 2.0 + 0.009, 0.034, "ink");
        if h.many > 1 { text("×" + h.many, x + s / 2.0 - 0.008, y + s / 2.0 - 0.008, 0.036, "light"); }
        if h.after != () {
            let says = switch h.after[0] { "home" => "after " + h.after[1] + " home", "past" => "after " + h.after[1] + " pass", _ => "gate open" };
            let w = 0.03 + says.len() * 0.0165; let a = limit(x, w / 2.0 + 0.01, 0.99 - w / 2.0);
            rect(a - w / 2.0, y + s / 2.0 - 0.004, w, 0.042, 0.02, "star"); text(says, a, y + s / 2.0 + 0.018, 0.031, "ink");
        }
    }
}

/* ---- Going back ---- */

fn remember() {
    if this.snaps.len() > 9 { this.snaps.remove(0); }
    this.snaps.push(#{ t: this.t, goos: this.goos, left: this.left, log: this.log.len(), out: this.out, home: this.home, gone: this.gone, opened: this.opened });
}
fn go_back() {
    if this.snaps.len() == 0 { return false; }
    if this.snaps.len() > 1 && this.t - this.snaps[-1].t < 9 { this.snaps.pop(); }
    let s = this.snaps[-1];
    while this.log.len() > s.log { let c = this.log.pop(); this.map[c[1]][c[0]] = c[2]; }
    this.t = s.t; this.goos = s.goos; this.left = s.left; this.out = s.out; this.home = s.home; this.gone = s.gone; this.last = s.t; this.opened = s.opened;
    // (Those who came through the door in that moment do so again)
    if this.t > 2 && (this.t - 3) % this.plan.every == 0 && this.out < this.plan.count { this.t -= 1; this.snaps.pop(); }
    this.part = 0.0; this.quiet = 0; this.wait = 0.0; this.shows = []; this.phase = "play"; this.aim = ();
    this.gather();
    sound("back");
    true
}

/* ---- The end of a level ---- */

fn finish() {
    let stars = this.earned();
    this.phase = if stars > 0 { "won" } else { "lost" };
    this.wait = 0.0; this.aim = (); this.fast = false; this.still = false;
    if stars == 0 { sound("lose"); return; }
    while this.stars.len() < this.stage { this.stars.push(0); }
    this.stars[this.stage - 1] = max(this.stars[this.stage - 1], stars);
    sound("win");
    for k in 0..4 { burst(0.2 + k * 0.2, 0.45, color_of(k), 20); }
}

fn go_to(stage) {
    this.stage = stage;
    this.hinted = 0; this.pointed = [];
    this.begin();
    if stage > by_hand() { this.tell("endless"); } else if (stage - 1) % 6 == 0 { this.tell("land" + this.plan.land); }
}

/* ---- What can be pressed ---- */

fn after_buttons() {
    if this.phase == "won" { [["next", "Next"], ["again", "Again"], ["map", "Map"]] } else { [["back", "Go Back a Bit"], ["again", "Again"], ["map", "Map"]] }
}
fn job_list() { let all = []; for job in kinds() { if this.plan.jobs[job] != () { all.push(job); } } all }

fn job_spots() {
    let jobs = this.job_list();
    let n = jobs.len();
    let lines = if n > 5 { 2 } else { 1 };
    let each = (n + lines - 1) / lines;
    let w = min((0.95 - 0.015 * (each - 1)) / each, 0.225);
    let h = if lines == 2 { 0.097 } else { 0.175 };
    let all = [];
    for i in 0..n {
        let row = i / each;
        let many = if row == lines - 1 { n - each * row } else { each };
        let x = 0.5 - (many * w + (many - 1) * 0.015) / 2.0;
        all.push(#{ id: "job " + jobs[i], x: x + (i % each) * (w + 0.015), y: if lines == 2 { 1.172 + row * 0.103 } else { 1.18 }, w: w, h: h, label: title(jobs[i]) + ", " + this.left[jobs[i]] + " left. " + does(jobs[i]) });
    }
    all
}
fn bar_spots() {
    let y = 1.387;
    let all = [#{ id: "map", x: 0.03, y: y, w: 0.13, h: 0.1, label: "Map of the levels" }, #{ id: "again", x: 0.175, y: y, w: 0.13, h: 0.1, label: "Start this level again" }];
    if this.phase == "ready" { all.push(#{ id: "begin", x: 0.32, y: y, w: 0.47, h: 0.1, label: "Open the door" }); all.push(#{ id: "hint", x: 0.805, y: y, w: 0.165, h: 0.1, label: "Show where a job belongs" }); return all; }
    all.push(#{ id: "back", x: 0.32, y: y, w: 0.13, h: 0.1, label: "Go back a few seconds" });
    let done = this.home >= this.plan.need;
    all.push(#{ id: "still", x: 0.465, y: y, w: if done { 0.13 } else { 0.165 }, h: 0.1, label: if this.still { "Go on" } else { "Pause, and give jobs while everyone waits" } });
    all.push(#{ id: "fast", x: if done { 0.61 } else { 0.645 }, y: y, w: if done { 0.13 } else { 0.165 }, h: 0.1, label: if this.fast { "Slower" } else { "Faster" } });
    if !done { all.push(#{ id: "hint", x: 0.825, y: y, w: 0.145, h: 0.1, label: "Show where a job belongs" }); }
    if done { all.push(#{ id: "done", x: 0.755, y: y, w: 0.215, h: 0.1, label: "Finish with " + this.home + " home" }); }
    all
}

fn stars_of(n) { if n <= this.stars.len() { this.stars[n - 1] } else { 0 } }
fn page_places() { map_places(6, 0.2, 0.42, 0.6, 0.62) }
fn reached() { let n = 1; while n <= this.stars.len() && this.stars[n - 1] > 0 { n += 1; } n }
fn page_spots() {
    let all = [];
    let first = this.land * 6;
    let places = page_places();
    let reached = this.reached();
    for i in 0..6 {
        let n = first + i + 1;
        if n <= reached { let s = this.stars_of(n); all.push(#{ id: "stop" + n, x: places[i][0] - 0.085, y: places[i][1] - 0.085, w: 0.17, h: 0.17, label: n + ", " + content("levels")[n - 1].name + if s > 0 { ", " + s + " of 3 stars" } else { "" } }); }
    }
    if this.land > 0 { all.push(#{ id: "before", x: 0.04, y: 0.13, w: 0.13, h: 0.1, label: "The land before" }); }
    if this.land < 3 { all.push(#{ id: "after", x: 0.83, y: 0.13, w: 0.13, h: 0.1, label: "The next land" }); }
    all.push(#{ id: "close", x: 0.04, y: 1.35, w: 0.3, h: 0.12, label: "Back to the level" });
    if reached > by_hand() { all.push(#{ id: "stop" + reached, x: 0.37, y: 1.35, w: 0.59, h: 0.12, label: "Level " + reached + ", on the long way" }); }
    all
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.open { return this.page_spots(); }
    if this.phase == "won" || this.phase == "lost" { return if this.wait > 0.6 { card_spots(this.after_buttons()) } else { [] }; }
    let all = this.bar_spots();
    all.append(this.job_spots());
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return true; }
    if id == "back" { this.go_back(); return true; }
    if id == "hint" { return this.hint_pressed(); }
    sound("tap");
    if id.starts_with("job ") { this.job = id.sub_string(4); }
    else if id.starts_with("stop") { this.go_to(parse_int(id.sub_string(4))); }
    else {
        switch id {
            "map" => { this.open = true; this.land = min((this.stage - 1) / 6, 3); this.page = scenery(this.land); }
            "close" => { this.open = false; this.page = []; }
            "before" => { this.land -= 1; this.page = scenery(this.land); }
            "after" => { this.land += 1; this.page = scenery(this.land); }
            "again" => this.begin(),
            "next" => this.go_to(this.stage + 1),
            "begin" => { this.phase = "play"; sound("gate"); }
            "still" => this.still = !this.still,
            "fast" => this.fast = !this.fast,
            "done" => this.finish(),
            _ => ()
        }
    }
    true
}

fn on_press(x, y) {
    this.cursor = ();
    if this.talking() || this.open || this.phase != "play" { return false; }
    if y < top() || y > 1.165 { return false; }
    this.aim = [x, y];
    true
}
fn on_move(x, y) { if this.aim == () { return false; } this.aim = [x, y]; true }
fn on_release(x, y) {
    if this.aim == () { return false; }
    this.aim = ();
    if this.phase == "play" && y < 1.2 { this.use_at([x, y]); }
    true
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if key == "m" { return this.on_spot(if this.open { "close" } else { "map" }); }
    if this.open || this.phase == "won" || this.phase == "lost" { return false; }
    if key == "h" { return this.hint_pressed(); }
    if key == "j" {
        let jobs = this.job_list();
        this.job = jobs[(jobs.index_of(this.job) + 1) % jobs.len()];
        sound("tap");
        return true;
    }
    if ["1", "2", "3", "4", "5", "6", "7", "8"].contains(key) { let jobs = this.job_list(); let n = parse_int(key); if n > jobs.len() { return false; } this.job = jobs[n - 1]; sound("tap"); return true; }
    if this.phase == "ready" { if key == " " || key == "p" { return this.on_spot("begin"); } return false; }
    switch key {
        "p" => this.on_spot("still"),
        "f" => this.on_spot("fast"),
        "r" => this.go_back(),
        "Enter" | " " => { if this.cursor == () { this.cursor = [0.5, 0.6]; } else { this.use_at(this.cursor); } true }
        "ArrowLeft" | "ArrowRight" | "ArrowUp" | "ArrowDown" => { if this.cursor == () { this.cursor = [0.5, 0.6]; } true }
        _ => false
    }
}

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.aim != () && fingers().len() == 0 { this.aim = (); }
    if this.talk_frame(seconds) || this.open { return true; }
    for i in 0..this.shows.len() { this.shows[i].age += seconds; }
    while this.shows.len() > 0 && this.shows[0].age > 3.0 { this.shows.remove(0); }
    if this.phase == "won" || this.phase == "lost" { this.wait += seconds; return true; }
    if this.phase != "play" { return true; }
    if this.cursor != () {
        let way = this.steer();
        this.cursor = [limit(this.cursor[0] + way[0] * seconds * 0.62, 0.02, 0.98), limit(this.cursor[1] + way[1] * seconds * 0.62, top() + 0.02, 1.15)];
    }
    // (Everybody slows down while a finger looks for somebody)
    let speed = if this.still { 0.0 } else if this.aim != () { 0.2 } else if this.fast { 3.0 } else { 1.0 };
    this.part += seconds * setting("pace") * speed;
    while this.part >= 1.0 && this.phase == "play" { this.part -= 1.0; this.tick(); if demo() && this.look_out() { break; } }
    true
}

/* ---- The demo ---- */

fn watch_start() { this.hush(); this.go_to(by_hand() + 30 + random(400)); this.hush(); this.step = 0; this.turn = (); }
// Whether somebody just came to where the level's next job belongs. Everybody waits then, as with Pause
fn look_out() {
    if this.turn != () || this.step >= this.plan.answer.len() { return false; }
    let a = this.plan.answer[this.step];
    if a[0] == "home" { if this.home >= a[1] { this.step += 1; } return false; }
    if a[0] == "free" { this.turn = a; this.still = true; return true; }
    for g in this.goos {
        if g.x != a[1] || abs(g.y - a[2]) > 1 || (a.len() > 3 && a[3] != g.d) || g.want != "" || (g.s != "walk" && g.s != "dig") || g.s == a[0] { continue; }
        this.turn = [a[0], g.id]; this.still = true;
        return true;
    }
    false
}
fn next_press() {
    if this.phase == "ready" { if this.turn == () { this.turn = false; return ["wait", 2.0]; } this.turn = (); return #{ act: ["spot", "begin"], aim: 0.8, rest: 0.4 }; }
    if this.phase != "play" { if this.wait < 0.7 { return (); } if this.end_seen != true { this.end_seen = true; return ["wait", 3.0]; } return "next"; }
    let to = this.turn;
    if to == () {
        if this.still { return #{ act: ["spot", "still"], aim: 0.35, rest: 0.2 }; }
        if !this.fast && this.t > 40 { return #{ act: ["spot", "fast"], aim: 0.5, rest: 0.2 }; }
        return ();
    }
    let was = this.tried == to; this.tried = to;
    if to[0] == "free" { let at = seen(to[1], to[2]); this.turn = (); this.step += 1; return #{ act: ["press", at[0], at[1]], aim: 0.7, rest: 0.4 }; }
    let i = -1; for k in 0..this.goos.len() { if this.goos[k].id == to[1] { i = k; } }
    let g = this.goos[i];
    if i < 0 || g.want == to[0] || g.s == to[0] || (to[0] == "leaf" && g.leaf) { this.turn = (); this.step += 1; return ["wait", 0.3]; }
    if this.job != to[0] { this.tried = (); return #{ act: ["spot", "job " + to[0]], aim: 0.7, rest: 0.3 }; }
    // (In a crowd a finger may get somebody else)
    let at = this.place(g);
    if was || this.chosen([at[0], at[1] - 0.025]) != i { this.give(i, to[0]); return ["wait", 0.4]; }
    #{ act: ["press", at[0], at[1] - 0.025], aim: 0.8, rest: 0.3 }
}

fn finished() { false }

fn status() { this.home + " of " + this.plan.count + " home. " + this.plan.need + " needed" }

/* ---- Drawing ---- */

fn theme() { #{ shade: "shade", panel: "panel", button: "button" } }
fn color_of(id) { "little" + (id % 5) }
fn seen(x, y) { [(x + 0.5) * size(), top() + (y + 1) * size()] }
// Where a goo's foot is now, on its way from one square to the next
fn place(g) { let p = this.part; seen(g.px + (g.x - g.px) * p, g.py + (g.y - g.py) * p) }

fn draw_ground(rows, look, part, lamps) {
    rows.earth(#{ x: 0, y: top(), size: size(), part: part, soil: look.soil, top: look.top, stone: look.stone, wall: look.wall, grows: look.grows, dark: look.dark, light: look.light, lamps: lamps });
}

fn draw() {
    if this.open { this.draw_page(); this.draw_talk(); return; }
    let plan = this.plan;
    let look = this.look();
    let lamps = [];
    if look.dark > 0.0 {
        for l in plan.lamps ?? [] { let at = seen(l[0], l[1]); lamps.push([at[0], at[1], 0.42]); }
        let at = seen(plan.home[0], plan.home[1] - 3); lamps.push([at[0], at[1], 0.36]);
        at = seen(plan.door[0], plan.door[1]); lamps.push([at[0], at[1], 0.3]);
    }
    draw_ground(this.map, look, "back", lamps);
    this.draw_things(plan, look);
    // (Each walker is drawn as its own `this`, since handing sixty of them over by value copies every one)
    let now = this.t + this.part;
    let part = this.part;
    let walkers = [];
    for g in this.goos { if staying(g.s) { this.draw_staying(g); } else { g.windy = g.leaf && this.in_wind(g); walkers.push(g); } }
    for g in walkers { g.draw_goo(now, part); }
    draw_ground(this.map, look, "front", lamps);
    if plan.gloom != () { for p in plan.gloom { this.draw_gloom(p); } }
    for s in this.shows { this.draw_show(s); }
    if this.phase != "won" { this.draw_hints(); }
    this.draw_aim();
    this.draw_bars();
    if this.phase == "ready" && (this.hinted ?? 0) == 0 { this.draw_goal(); }
    if (this.phase == "won" || this.phase == "lost") && this.wait > 0.6 {
        let good = this.phase == "won";
        draw_card(#{ title: if good { if this.earned() == 3 { "Everyone's safe!" } else { "Well done!" } } else { "Too few got home" }, good: good, stars: if good { this.earned() } else { () }, goo: "little" + (this.stage % 5), says: this.home + " of " + plan.count + " home" + if good { "" } else { ", and " + plan.need + " needed" } }, this.after_buttons());
    }
    this.draw_talk();
}

// The pipe they come from, their home, lamps, wind, and buttons
fn draw_things(plan, look) {
    if plan.wind != () {
        for w in plan.wind {
            let a = seen(w[0], w[1] - 1);
            let wide = w[2] * size();
            let high = w[3] * size();
            glow(a[0] - 0.01, a[1], wide, high, 0.03, fade("light", 0.16));
            for k in 0..w[3] / 3 {
                let up = (this.t + this.part) * 0.05 + k * 0.37;
                up -= up.floor();
                let x = a[0] - 0.01 + wide * (0.2 + 0.6 * ((k * 0.618) % 1.0)) + wave(2.0, k) * 0.006;
                plain_rect(x, a[1] + high * (1.0 - up), 0.006, 0.045, fade("light", 0.5 * (1.0 - up) * min(up * 5.0, 1.0)));
            }
            rect(a[0] - 0.012, a[1] + high - 0.004, wide + 0.004, 0.02, 0.008, "steel");
        }
    }
    for l in plan.lamps ?? [] { draw_lamp(l, look); }
    if plan.button != () {
        let b = seen(plan.button[0], plan.button[1]);
        rect(b[0] - 0.035, b[1] - 0.014, 0.07, 0.018, 0.008, "steel");
        rect(b[0] - 0.024, b[1] - if this.opened { 0.018 } else { 0.034 }, 0.048, 0.024, 0.011, if this.opened { "good" } else { "bad" });
        plain_sign("star", b[0] - 0.02, b[1] - 0.085, 0.04, 0.04, if this.opened { fade("star", 0.4) } else { "star" });
    }
    // The door is a pipe with goo about to drip from it
    let d = seen(plan.door[0], plan.door[1]);
    let busy = changed("out", this.out);
    glow(d[0] - 0.06, d[1] - 0.05, 0.12, 0.09, 0.05, fade("light", 0.25));
    // (It comes out of the ceiling above it, or down from the sky)
    let up = plan.door[1] - 2;
    while up > 0 && !this.hard(plan.door[0], up) { up -= 1; }
    let from = if up > 0 { min(seen(0, up)[1] - 0.02, d[1] - 0.075) } else { top() - 0.05 };
    tube([[d[0], from], [d[0], d[1] - 0.045]], 0.078, "pipe");
    rect(d[0] - 0.053, d[1] - 0.075, 0.106, 0.036, 0.014, "pipe");
    plain_oval(d[0] - 0.036, d[1] - 0.049, 0.072, 0.014, fade("shade", 0.9));
    pool(d[0] - 0.026, d[1] - 0.05, 0.052, 0.016 + 0.012 * busy + 0.004 * wave(2.0, 0), 0.008, color_of(this.out + 1));
    draw_home(seen(plan.home[0], plan.home[1]), this.home);
}

fn draw_lamp(l, look) {
    let at = seen(l[0], l[1]);
    let swing = wave(1.3, l[0]) * 0.004;
    glow(at[0] - 0.06 + swing, at[1] - 0.06, 0.12, 0.12, 0.06, fade(look.light, 0.5));
    line(at[0], at[1] - 0.06, at[0] + swing, at[1] - 0.024, 0.005, "steel");
    sign("drop", at[0] - 0.02 + swing, at[1] - 0.026, 0.04, 0.05, look.light);
}

// A mushroom house, whose window lights up when somebody comes in
fn draw_home(at, home) {
    let glad = changed("home", home);
    let x = at[0];
    let y = at[1] + 0.004;
    glow(x - 0.1, y - 0.15, 0.2, 0.17, 0.06, fade("star", 0.35 + 0.3 * glad));
    rect(x - 0.048, y - 0.085, 0.096, 0.09, 0.022, "stem");
    rect(x - 0.026, y - 0.062, 0.052, 0.068, 0.026, "door");
    plain_rect(x - 0.019, y - 0.05, 0.038, 0.054, fade("star", 0.55 + 0.45 * glad));
    let up = 0.012 * glad;
    // Its cap, with spots
    goo(#{ name: "cap", x: x - 0.085, y: y - 0.158 - up, w: 0.17, h: 0.09, color: "cap", mood: "none", foot: 0.35, clear: 0.0, loose: 0.6 });
    for s in [[-0.045, -0.115, 0.026], [0.004, -0.137, 0.032], [0.045, -0.108, 0.022]] { oval(x + s[0] - s[2] / 2.0, y + s[1] - s[2] / 2.0 - up, s[2], s[2] * 0.85, "stem"); }
}

fn draw_gloom(p) {
    let a = seen(p[0], p[1]);
    let x = a[0] - 0.02;
    let y = a[1] - 0.012 + wave(1.1, p[0]) * 0.002;
    let w = p[2] * size() + 0.02;
    let h = p[3] * size() + 0.012;
    pool(x, y, w, h, 0.014, "gloom");
    // It dozes, and one of its bubbles comes up now and then
    let n = max(p[2] / 9, 1);
    for i in 0..n {
        let mid = x + w * (i + 0.5) / n;
        goo(#{ name: "gloom" + p[0] + i, x: mid - 0.026, y: y - 0.002, size: min(0.052, h), color: "gloom", mood: "asleep", body: false, loose: 0.0 });
        let up = (this.t + this.part) * 0.03 + i * 0.4 + p[0] * 0.13;
        up -= up.floor();
        plain_oval(mid + 0.03, y - up * 0.06, 0.012, 0.012, fade("gloomy", 0.8 * (1.0 - up)));
    }
}

fn draw_goo(now, p) {
    let state = this.s;
    let x = (this.px + (this.x - this.px) * p + 0.5) * size();
    let y = top() + (this.py + (this.y - this.py) * p + 1) * size();
    let color = color_of(this.id);
    let mood = switch state { "dig" | "munch" => "angry", "fly" => "joy", "climb" => "happy", "fall" => if this.leaf { "joy" } else if this.fell > 6 { "surprised" } else { "happy" }, _ => "happy" };
    let shaking = if state == "dig" || state == "munch" { sin(now * 9.0) * 0.003 } else { 0.0 };
    // (Walking is a small hop for every square)
    let hop = if state == "walk" { abs(sin(now * 3.1416 + this.id)) * 0.006 } else { 0.0 };
    if this.leaf {
        let open = state == "fall" && this.fell > 1 || state == "fall" && this.windy;
        if open { line(x, y - 0.03, x, y - 0.075, 0.005, "stalk"); sign("leaf", x - 0.024, y - 0.122, 0.048, 0.085, "leaf", 90 + wave(2.0, this.id) * 8.0); }
        else { sign("leaf", x - 0.012, y - 0.082 - hop, 0.024, 0.036, "leaf", 25); }
    }
    goo(#{ name: "g" + this.id, x: x - 0.029 + shaking, y: y - 0.052 - hop, w: 0.058, h: 0.056, color: color, mood: mood, look_x: this.d * 0.8, look_y: if state == "dig" { 0.8 } else { 0.0 }, clear: 0.35 });
    if this.want != "" {
        plain_oval(x - 0.022, y - 0.106 - hop, 0.044, 0.044, "light");
        draw_job(this.want, x, y - 0.084 - hop, 0.034, color);
    }
    if state == "dig" || state == "munch" { rect(x - 0.02, y - 0.06, 0.04, 0.016, 0.008, "star"); }
}

fn draw_staying(g) {
    let color = color_of(g.id);
    let name = "g" + g.id;
    let at = seen(g.x, g.y);
    let puffed = min(grow(name + g.s + g.since), 1.1);
    switch g.s {
        "stop" => { goo(#{ name: name, x: at[0] - 0.045 * puffed, y: at[1] - 0.078 * puffed, w: 0.09 * puffed, h: 0.082 * puffed, color: color, mood: "angry", clear: 0.3 }); plain_sign("cross", at[0] - 0.014, at[1] - 0.112, 0.028, 0.028, "bad"); }
        "cushion" => goo(#{ name: name, x: at[0] - 0.068 * puffed, y: at[1] - 0.05, w: 0.136 * puffed, h: 0.054, color: color, mood: "sleepy", clear: 0.3 }),
        "spring" => {
            let used = 0.0;
            for i in 0..3 { let y = at[1] - 0.07 - i * 0.022 - (0.5 + 0.5 * wave(4.0, 0)) * 0.012; plain_sign("arrow", at[0] - 0.013, y, 0.026, 0.02, fade("star", 1.0 - i * 0.28), -90); }
            goo(#{ name: name, x: at[0] - 0.042 * puffed, y: at[1] - 0.044 - used, w: 0.084 * puffed, h: 0.048, color: color, mood: "surprised", clear: 0.3 });
        }
        "bridge" => {
            let b = seen(g.to[0], g.to[1]);
            let end = [at[0] + (b[0] - at[0]) * min(puffed, 1.0), at[1] + (b[1] - at[1]) * min(puffed, 1.0)];
            tube([[at[0], at[1] + 0.012], [end[0], end[1] + 0.012]], 0.034, color);
            let sag = wave(1.6, g.id) * 0.002;
            goo(#{ name: name, x: (at[0] + end[0]) / 2.0 - 0.033, y: (at[1] + end[1]) / 2.0 - 0.019 + sag, w: 0.066, h: 0.062, color: color, mood: "worried", body: false, loose: 0.0 });
        }
        "ladder" => {
            let b = seen(g.x, g.to[1]);
            let y = at[1] + (b[1] - at[1]) * min(puffed, 1.0);
            let x = at[0] + g.d * 0.012;
            tube([[x, at[1] - 0.008], [x, y - 0.004]], 0.03, color);
            for k in 1..((at[1] - y) / 0.028).to_int() { line(x - 0.02, at[1] - k * 0.028, x + 0.02, at[1] - k * 0.028, 0.008, mix(color, "light", 0.45)); }
            goo(#{ name: name, x: x - 0.03, y: y - 0.036, w: 0.06, h: 0.056, color: color, mood: "worried", look_y: -0.8, clear: 0.3 });
        }
        _ => ()
    }
}

// A job as a little picture around a point: for its button, and over a goo that's waiting to do it
fn draw_job(job, x, y, s, color) {
    let face = #{ x: x - s * 0.33, y: y - s * 0.33, size: s * 0.66, color: color, mood: "happy", loose: 0.0, clear: 0.2 };
    switch job {
        "bridge" => {
            rect(x - s * 0.62, y + s * 0.02, s * 0.3, s * 0.44, s * 0.08, "soil"); rect(x + s * 0.32, y + s * 0.02, s * 0.3, s * 0.44, s * 0.08, "soil");
            tube([[x - s * 0.45, y - s * 0.06], [x + s * 0.45, y - s * 0.06]], s * 0.26, color);
            face.y = y - s * 0.38; face.body = false; goo(face);
        }
        "ladder" => {
            rect(x + s * 0.12, y - s * 0.44, s * 0.4, s * 0.92, s * 0.08, "soil");
            tube([[x - s * 0.02, y + s * 0.38], [x - s * 0.02, y - s * 0.2]], s * 0.22, color);
            for k in 0..3 { line(x - s * 0.18, y + s * (0.36 - k * 0.18), x + s * 0.14, y + s * (0.36 - k * 0.18), s * 0.06, mix(color, "light", 0.45)); }
            face.x = x - s * 0.3; face.y = y - s * 0.55; face.size = s * 0.54; goo(face);
        }
        "munch" => {
            rect(x + s * 0.14, y - s * 0.42, s * 0.42, s * 0.84, s * 0.08, "soil");
            face.x = x - s * 0.4; face.mood = "joy"; goo(face);
            plain_sign("arrow", x + s * 0.2, y - s * 0.14, s * 0.28, s * 0.28, "light");
        }
        "dig" => {
            rect(x - s * 0.5, y + s * 0.04, s, s * 0.42, s * 0.08, "soil");
            face.y = y - s * 0.52; face.mood = "angry"; goo(face);
            plain_sign("arrow", x - s * 0.14, y + s * 0.13, s * 0.28, s * 0.28, "light", 90);
        }
        "stop" => {
            face.x = x - s * 0.45; face.y = y - s * 0.4; face.size = s * 0.9; face.mood = "angry"; goo(face);
            plain_sign("cross", x + s * 0.22, y - s * 0.5, s * 0.3, s * 0.3, "bad");
        }
        "cushion" => {
            face.x = x - s * 0.55; face.y = y + s * 0.02; face.w = s * 1.1; face.h = s * 0.44; face.mood = "sleepy"; goo(face);
            plain_sign("arrow", x - s * 0.13, y - s * 0.42, s * 0.26, s * 0.26, "star", 90);
        }
        "leaf" => {
            line(x, y, x, y - s * 0.25, s * 0.06, "stalk");
            sign("leaf", x - s * 0.2, y - s * 0.72, s * 0.4, s * 0.8, "leaf", 90);
            face.y = y - s * 0.12; face.mood = "joy"; face.size = s * 0.6; face.x = x - s * 0.3; goo(face);
        }
        _ => {
            face.x = x - s * 0.44; face.y = y + s * 0.02; face.w = s * 0.88; face.h = s * 0.44; face.mood = "surprised"; goo(face);
            for i in 0..2 { plain_sign("arrow", x - s * 0.13, y - s * (0.2 + i * 0.24), s * 0.26, s * 0.22, "star", -90); }
        }
    }
}

// Those who got home hop in, and the rest are carried off in a bubble, a little dizzy
fn draw_show(s) {
    let at = seen(s.x, s.y);
    if s.kind == "home" {
        if s.age < 0.45 { let p = s.age / 0.45; let to = seen(this.plan.home[0], this.plan.home[1]); let z = 0.056 * (1.0 - p * 0.6); goo(#{ x: at[0] + (to[0] - at[0]) * p - z / 2.0, y: at[1] - z - sin(p * 3.14) * 0.03, size: z, color: color_of(s.id), mood: "joy" }); }
        return;
    }
    if s.age < 0.35 && s.kind == "splat" { let w = 0.06 + s.age * 0.16; pool(at[0] - w / 2.0, at[1] - 0.016, w, 0.02, 0.01, color_of(s.id)); return; }
    let up = (s.age - 0.3) * 0.17 + s.age * s.age * 0.04;
    let x = at[0] + sin(s.age * 3.0 + s.id) * 0.012;
    let y = at[1] - 0.03 - max(up, 0.0);
    let gone = limit(3.0 - s.age, 0.0, 1.0);
    goo(#{ x: x - 0.022, y: y - 0.022, size: 0.044, color: color_of(s.id), mood: "dizzy" });
    plain_oval(x - 0.04, y - 0.04, 0.08, 0.08, fade("light", 0.28 * gone));
    ring(x - 0.04, y - 0.04, 0.08, 0.08, 0.004, fade("light", 0.9 * gone));
    plain_oval(x - 0.022, y - 0.027, 0.018, 0.012, fade("light", 0.9 * gone));
}

// Who a finger, the mouse, or the arrow keys are on
fn draw_aim() {
    let at = if this.aim != () { this.aim } else { this.cursor };
    if at == () || this.phase != "play" { return; }
    if this.aim == () { ring(at[0] - 0.045, at[1] - 0.045, 0.09, 0.09, 0.008, "light"); plain_oval(at[0] - 0.006, at[1] - 0.006, 0.012, 0.012, "light"); }
    let i = this.chosen(at);
    if i < 0 { return; }
    let g = this.goos[i];
    let p = this.place(g);
    let free = staying(g.s);
    if g.to != () { let b = seen(g.to[0], g.to[1]); p = [(p[0] + b[0]) / 2.0, (p[1] + b[1]) / 2.0]; }
    ring(p[0] - 0.048, p[1] - 0.072, 0.096, 0.096, 0.009, "star");
    let says = if free { "Let go" } else { title(this.job) };
    let w = 0.06 + says.len() * 0.024;
    let x = limit(p[0] - w / 2.0, 0.02, 0.98 - w);
    let y = max(p[1] - 0.19, 0.13);
    rect(x, y, w, 0.07, 0.034, if free { "good" } else { "button" });
    text(says, x + w / 2.0, y + 0.036, 0.042, "light");
}

fn draw_bars() {
    let plan = this.plan;
    badge(this.stage + ". " + plan.name, 0.02, 0.018, 0.5);
    // How many are home, and what's needed
    let m = this.marks();
    rect(0.535, 0.018, 0.445, 0.085, 0.042, "shade");
    draw_small_home(0.585, 0.06);
    text(this.home + "/" + plan.need, 0.685, 0.062, 0.052, if this.home >= plan.need { "done" } else { "light" });
    for i in 0..3 { let on = this.home >= m[i]; let g = if on { min(grow("mark" + this.stage + i), 1.2) } else { 1.0 }; sign("star", 0.805 + i * 0.056 - 0.024 * g, 0.06 - 0.024 * g, 0.048 * g, 0.048 * g, if on { "star" } else { fade("light", 0.25) }); }

    for s in this.job_spots() {
        let job = s.id.sub_string(4);
        let left = this.left[job];
        let on = job == this.job;
        let tall = s.h > 0.12;
        if on { rect(s.x - 0.008, s.y - 0.008, s.w + 0.016, s.h + 0.016, 0.038, "star"); }
        rect(s.x, s.y, s.w, s.h, 0.032, if on { "chosen" } else { "tile" });
        if tall { draw_job(job, s.x + s.w * 0.43, s.y + 0.065, 0.092, if left > 0 { "little0" } else { "off" }); text(title(job), s.x + s.w / 2.0, s.y + 0.143, min(0.038, s.w * 0.195), "light"); }
        else { draw_job(job, s.x + 0.052, s.y + 0.036, 0.056, if left > 0 { "little0" } else { "off" }); text(title(job), s.x + s.w / 2.0, s.y + 0.081, 0.031, "light"); }
        let r = if tall { 0.056 } else { 0.05 };
        rect(s.x + s.w - r - 0.006, s.y + 0.006, r, r, r / 2.0, if left > 0 { "good" } else { "off" });
        text(left, s.x + s.w - r / 2.0 - 0.006, s.y + 0.006 + r / 2.0 + 0.001, r * 0.8, "light");
    }
    for b in this.bar_spots() {
        if b.id == "begin" { let big = 1.0 + 0.012 * wave(3.0, 0); draw_button(b, "Open the Door", "good", true); continue; }
        if b.id == "hint" { draw_button(b, "Hint"); continue; }
        if b.id == "done" { draw_button(b, "Done", "good", true); continue; }
        let on = b.id == "still" && this.still || b.id == "fast" && this.fast;
        rect(b.x, b.y, b.w, b.h, 0.036, if on { "star" } else { "tile" });
        draw_mark(b.id, b.x + b.w / 2.0, b.y + b.h / 2.0, if on { "ink" } else { "light" }, this.still);
    }
}

fn draw_small_home(x, y) { rect(x - 0.014, y - 0.004, 0.028, 0.03, 0.007, "stem"); goo(#{ x: x - 0.03, y: y - 0.031, w: 0.06, h: 0.038, color: "cap", mood: "none", foot: 0.3, clear: 0.0, loose: 0.0 }); }

fn draw_mark(id, x, y, ink, still) {
    switch id {
        "map" => { tube([[x - 0.03, y + 0.024], [x + 0.004, y + 0.012], [x - 0.008, y - 0.008], [x + 0.028, y - 0.024]], 0.009, ink); plain_oval(x - 0.04, y + 0.014, 0.022, 0.022, "star"); plain_oval(x + 0.018, y - 0.036, 0.022, 0.022, "star"); }
        "again" => { ring(x - 0.026, y - 0.026, 0.052, 0.052, 0.009, ink); plain_rect(x + 0.008, y - 0.03, 0.026, 0.024, "tile"); plain_sign("arrow", x + 0.004, y - 0.036, 0.026, 0.026, ink, 40); }
        "back" => { for i in 0..2 { plain_sign("arrow", x - 0.032 + i * 0.028, y - 0.02, 0.032, 0.04, ink, 180); } }
        "still" => { if still { plain_sign("arrow", x - 0.018, y - 0.024, 0.042, 0.048, ink); } else { for i in 0..2 { rect(x - 0.02 + i * 0.026, y - 0.023, 0.014, 0.046, 0.005, ink); } } }
        _ => { for i in 0..2 { plain_sign("arrow", x - 0.028 + i * 0.028, y - 0.02, 0.032, 0.04, ink); } }
    }
}

// Before the door opens: what to do, and what's new
fn draw_goal() {
    if this.talking() { return; }
    let plan = this.plan;
    // Wherever it doesn't cover the door, the home, or the button
    let y = 0.95;
    let see = [plan.door, plan.home];
    if plan.button != () { see.push(plan.button); }
    for at in [0.95, 0.72, 0.5, 0.3, 0.14] {
        let clear = true;
        for p in see { let foot = seen(p[0], p[1])[1]; if foot > at - 0.01 && foot - 0.15 < at + 0.2 { clear = false; } }
        if clear { y = at; break; }
    }
    rect(0.05, y, 0.9, 0.2, 0.05, "shade");
    text("Get " + plan.need + " of " + plan.count + " home", 0.5, y + 0.05, 0.056, "star");
    text_box(plan.tip ?? does(this.job), 0.09, y + 0.085, 0.82, 0.105, 0.043, "light");
}

/* ---- The map ---- */

fn scenery(land) {
    let sky = if land == 0 { 0 } else { -1 };
    let all = table(74, cols(), sky);
    for x in 0..cols() {
        let floor = 53 + (sin(x * 0.21 + land) * 2.5 + sin(x * 0.09) * 2.0).to_int();
        for y in floor..74 { all[y][x] = 1; }
        // (Caves have walls and a roof)
        if land > 0 { let roof = 3 + (sin(x * 0.37 + land * 2) * 1.6 + cos(x * 0.16) * 2.4).to_int(); for y in 0..max(roof, 0) { all[y][x] = 1; } }
    }
    all
}

fn draw_page() {
    let look = lands()[this.land];
    let lamps = [];
    let places = page_places();
    let first = this.land * 6;
    let reached = this.reached();
    if look.dark > 0.0 { for i in 0..6 { if i % 2 == 0 || first + i + 1 == reached { lamps.push([places[i][0], places[i][1], 0.5]); } } }
    draw_ground(this.page, look, "both", lamps);
    rect(0.19, 0.125, 0.62, 0.11, 0.054, "shade");
    text(look.name, 0.5, 0.182, fits(look.name, 0.5, 0.066), "light");
    let got = 0;
    for s in this.stars { got += s; }
    badge("star", "star", got + "", 0.38, 0.018, 0.24);
    let stars = [];
    for i in 0..6 { stars.push(this.stars_of(first + i + 1)); }
    let here = this.stage - 1 - first;
    level_map(#{ places: places, first: first + 1, stars: stars, open: limit(reached - first, 0, 6), now: if here >= 0 && here < 6 { here } else { -1 }, size: 0.15, path: "path", paint: "button", closed: "off", star: "star", ink: "light" });
    for b in this.page_spots() {
        switch b.id {
            "close" => draw_button(b, "Back"),
            "before" => { rect(b.x, b.y, b.w, b.h, 0.04, "button"); plain_sign("arrow", b.x + 0.04, b.y + 0.026, 0.042, 0.048, "light", 180); }
            "after" => { rect(b.x, b.y, b.w, b.h, 0.04, "button"); plain_sign("arrow", b.x + 0.046, b.y + 0.026, 0.042, 0.048, "light"); }
            _ => if b.y > 1.3 { draw_button(b, "Level " + reached, "good", true); }
        }
    }
}
