// Goo Golf. A hole is a list of steps in `content`, read one after another as if walking from the tee to the cup, and `lay_out`
// turns them into ground, solid things, and what's drawn. Each step is a list with its name first:
//   f long rise                     straight on. l and r: degrees, how far from the middle of the bend, rise
//   w wide, kind name, rail n       how wide it is, what it's made of, and walls: 0 none, 1 left, 2 right, 3 both
//   gap long rise, drop down        nothing but water, and a step down. high and side start higher up, or further over
//   bridge long rise wide           a narrow bridge, tunnel long, and boost long power
//   cup ahead side                  the cup, from here
//   fork steps, end                 another way from here, and a wall across the end
// and what stands here, `ahead` and `side` (to the right) from where the last step ended:
//   post, bumper ahead side wide    block, sticky ahead side wide high deep turn
//   mill pace, bar ahead side long pace, hammer ahead every start, slider ahead side wide far every start
//   raft long every wide, lift rise every, gate ahead, mound ahead side wide high, bowl ahead side wide deep
//   pipe ahead side, out ahead side turn      where a pipe takes the ball in, and where it comes out
//   fan ahead side wide long push
//
// Yaw is in radians: 0 is away from the player along Z, and it grows to the right.

fn theme() { #{ button: "#2f7de0", good: "#2f9e55", star: "#ffc83d", path: "#f3dfae", gold: "#ffc83d" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: [5, 4, 5, 4], called: "Hole", wild: "Wild Green", more: "The Wild Greens", daily: false, low: 0.13 } }
fn trek_names(page) { let all = []; for h in content("holes" + page) { all.push(h.name); } all }
fn ball_size() { 0.56 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), best: [], players: 1, told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, phase: "aim", yaw: 0.0, cam: 0.0, power: 0.55, sling: (), keys: false, high: false, turn: 0, goos: [], rolling: [], wait: 0.0, trick: "", tricked: false, trick_time: 0.0,
        now: #{}, look: [], think: (), helped: false, came: 0.0, spin: 0.0, sums: [0, 0], back: (), tap: 0.0
    };
    game.trek.screen = "map";
    game.set_hole(1);
    game.tell("start");
    game
}

/* ---- Holes ---- */

fn hole_plan(n) {
    if n > 18 { return make_level(n - 18); }
    let land = trek_page(n);
    let plan = content("holes" + land)[n - trek_first(land)];
    plan.land = land;
    plan
}

// A made hole: some stretches one after another, each with an idea of its own
fn make(plan) {
    let land = switch plan.land { "meadow" => 0, "desert" => 1, "snow" => 2, _ => 3 };
    let steps = [["w", 4.4], ["f", 5.0]];
    let count = plan.long.round().to_int();
    let last = "";
    let side = if random(2) == 0 { 1 } else { -1 };
    let trick = plan.trick;
    let turned = 0;
    for i in 0..count {
        let name = pick(["bend", "bend", "hill", "mill", "posts", "slider", "island", "bridge", "bumpers", "ice", "tunnel", "boost", "hammer", "bars", "gate", "raft", "dip"]);
        if name == last || (name == "gate" && trick != "flat") || (name == "hammer" && plan.hard < 0.2) || (name == "bars" && plan.hard < 0.15) { name = "bend"; }
        last = name;
        switch name {
            "bend" => {
                // (It never turns so far that it could meet itself)
                let much = pick([35, 50, 70, 90]) * side;
                if abs(turned + much) > 95 { much = -much; }
                turned += much; side = -side;
                steps.push([if much > 0 { "r" } else { "l" }, abs(much), 4.0]); steps.push(["f", 3.0]);
            }
            "hill" => { let up = 0.7 + random() * 0.8; steps.push(["f", 4.0, up]); steps.push(["f", 1.5]); steps.push(["f", 4.0, -up]); steps.push(["f", 1.5]); }
            "dip" => { steps.push(["f", 3.0, -0.5]); steps.push(["mound", 1.5, 0.0, 2.4, 0.4]); steps.push(["f", 3.0]); steps.push(["f", 3.0, 0.5]); }
            "mill" => { steps.push(["f", 3.0]); steps.push(["mill", 40 + plan.hard * 25]); steps.push(["f", 4.5]); }
            "posts" => { steps.push(["post", 2.0, -1.0, 0.8]); steps.push(["post", 3.8, 0.9, 0.8]); steps.push(["f", 6.5]); }
            "bumpers" => { steps.push(["bumper", 2.0, 1.1, 1.1]); steps.push(["bumper", 3.6, -1.0, 1.1]); steps.push(["f", 6.5]); }
            "slider" => { steps.push(["slider", 2.5, -1.2, 1.7, 2.4, 3.4 - plan.hard, random()]); steps.push(["f", 5.0]); }
            "island" => { steps.push(["rail", 0]); steps.push(["f", 1.6, 0.35]); steps.push(["gap", 2.0 + plan.hard * 1.2, -0.35]); steps.push(["rail", 3]); steps.push(["f", 6.0]); }
            "bridge" => { steps.push(["bridge", 4.0 + plan.hard * 2.0, 0.0, 2.2 - plan.hard * 0.6]); steps.push(["f", 3.5]); }
            "ice" => { steps.push(["kind", "ice"]); steps.push(["f", 6.0]); steps.push(["kind", "fair"]); steps.push(["f", 1.5]); }
            "tunnel" => { steps.push(["tunnel", 5.0]); steps.push(["f", 2.0]); }
            "boost" => { steps.push(["boost", 3.0, 14.0]); steps.push(["f", 3.0]); }
            "hammer" => { steps.push(["f", 2.5]); steps.push(["hammer", 0.0, 3.0, random()]); steps.push(["f", 3.5]); }
            "bars" => { steps.push(["bar", 2.6, 0.0, 3.4, 60 + plan.hard * 30]); steps.push(["f", 5.6]); }
            "gate" => { steps.push(["gate", 2.0]); steps.push(["f", 4.0]); }
            _ => { steps.push(["rail", 0]); steps.push(["raft", 5.0, 5.0, 3.0]); steps.push(["rail", 3]); steps.push(["f", 3.5]); }
        }
    }
    if plan.bowl { steps.push(["w", 7.0]); steps.push(["f", 7.0]); steps.push(["bowl", -3.5, 0.0, 6.0, 0.4]); steps.push(["cup", -3.5, 0.0]); }
    else { steps.push(["f", 4.5]); steps.push(["cup", -1.6, [0.0, 0.8, -0.8][random(3)]]); }
    steps.push(["end"]);
    // One that runs into itself is made again
    let way = walk_of(steps);
    for a in 0..way.len() { for b in a + 1..way.len() { if way[b][3] - way[a][3] > 11.0 && distance(way[a][0], way[a][1], way[b][0], way[b][1]) < 8.5 { return; } } }
    #{ name: pick(["Mossy", "Wobbly", "Sleepy", "Windy", "Sticky", "Dizzy", "Bubbly", "Secret", "Lucky", "Crooked"]) + " " + pick(["Bend", "Run", "Loop", "Drop", "Corner", "Path", "Hollow", "Hop", "Mile", "Turn"]), land: land, trick: trick, par: 2 + (count * 0.5 + plan.hard).round().to_int(), steps: steps }
}

// Where steps go, as [x, z, yaw, how far along], without laying anything out
fn walk_of(steps) {
    let x = 0.0; let z = 0.0; let h = 0.0; let far = 0.0; let all = [];
    for s in steps {
        let long = switch s[0] { "f" | "gap" | "bridge" | "tunnel" | "boost" => s[1], "raft" => s[1], "lift" => 3.0, "l" | "r" => s[1] * 0.0174533 * s[2], _ => 0.0 };
        let parts = (long / 2.0).ceiling().to_int();
        for i in 0..parts {
            let by = if s[0] == "l" { -s[1] * 0.0174533 / parts } else if s[0] == "r" { s[1] * 0.0174533 / parts } else { 0.0 };
            h += by / 2.0; x += sin(h) * long / parts; z -= cos(h) * long / parts; h += by / 2.0; far += long / parts;
            all.push([x, z, h, far]);
        }
    }
    all
}

/* ---- Laying a hole out ---- */
// `b` is what's laid so far, with where the walk is now: x, z, y, h (its yaw), and w (how wide the way is)

fn set_hole(n) {
    this.laid = 0;
    this.lay_out();
    this.high = false; this.think = (); this.helped = false; this.back = (); this.rolling = [];
    this.turn = 0; this.goos = [];
    for p in 0..this.players { this.goos.push(#{ ball: this.new_ball(this.now.tee), strokes: 0, done: false, from: this.now.tee }); }
    this.wait = 0.0; this.phase = "fly"; this.came = 0.0; this.tricked = false; this.trick_time = 0.0; this.sling = (); this.power = 0.55;
    this.yaw = this.now.first; this.cam = this.yaw;
    let t = this.now.tee; this.look = [t[0], t[1], t[2]];
}
fn new_ball(at) { #{ x: at[0], y: at[1] + ball_size() / 2.0, z: at[2], vx: 0.0, vy: 0.0, vz: 0.0, size: ball_size(), light: 1.0, on: false, wet: false, rest: true, hole: -1 } }

// Makes the ground and what stands on it, unless that's there. A saved hole is laid out again when the game is opened.
fn lay_out() {
    let n = this.trek.level;
    if this.laid == n && !new_course("hole", n) { return; }
    let plan = hole_plan(n);
    let b = #{ x: 0.0, z: 0.0, y: 0.7, h: 0.0, w: 4.4, kind: "fair", rail: 3, run: [], rough: [], fair: [], more: [], way: [], solids: [], winds: [], bowls: [], pipes: [], outs: [], cup: [0.0, 0.0], tall: [], gates: [], extra: [], trees: [], fork: 0, mown: 0, stripes: [], wet: n > 18, land: plan.land, edge: [0.0, 0.0, 0.0, 0.0], far: 0.0 };
    b.begin_run();
    b.way.push([0.0, 0.7, 0.0, 0.0, 4.4, true]);
    b.wall(-b.w / 2.0 - 0.12, 0.0, b.w / 2.0 + 0.12, 0.0);
    for s in plan.steps { b.step(s); }
    b.end_run();
    // Everything goes to the right of and in front of the land's corner
    let edge = 11.0;
    let ox = edge - b.edge[0]; let oz = edge - b.edge[1];
    let wide = b.edge[2] - b.edge[0] + edge * 2.0; let deep = b.edge[3] - b.edge[1] + edge * 2.0;
    let parts = [];
    for list in [b.rough, b.fair, b.stripes, b.more] { for p in list {
        if p.way != () { let way = []; for q in p.way { way.push(if q.len() > 2 { [q[0] + ox, q[1] + oz, q[2]] } else { [q[0] + ox, q[1] + oz] }); } p.way = way; } else { p.x += ox; p.z += oz; }
        parts.push(p);
    } }
    let look = content("lands")[plan.land];
    let step = max(0.25, max(wide, deep) / 250.0);
    let holes = [[b.cup[0] + ox, b.cup[1] + oz, 0.62, pit_deep()]];
    for p in b.pipes { holes.push([p[0] + ox, p[1] + oz, 0.62, pit_deep()]); }
    // (Cut to behind the lining, so nothing shows between them)
    let pits = []; for h in holes { pits.push([h[0], h[1], h[2] + 0.035]); }
    land("hole", n, #{ pits: pits, wide: wide, deep: deep, step: step, base: -1.6, seed: n * 7, ragged: 0.0, parts: parts, shore: #{ kind: "sand", over: "rough", to: 0.16 }, kinds: [
        #{ name: "rough", color: look.rough, cliff: look.cliff, look: look.rough_look }, #{ name: "fair", color: look.fair, cliff: look.cliff, look: look.fair_look }, #{ name: "mown", color: mix(look.fair, "#ffffff", 0.2), cliff: look.cliff, look: look.fair_look }, #{ name: "sand", color: look.sand, cliff: look.cliff, look: "sand" },
        #{ name: "ice", color: "#a9e2ff", cliff: "#7fb6e0", look: "plain" }, #{ name: "trap", color: look.trap, cliff: look.trap, look: "sand" }, #{ name: "boost", color: look.boost, cliff: look.boost, look: "plain" } ] });
    let moves = [];
    for i in 0..b.solids.len() {
        b.solids[i].x += ox; b.solids[i].z += oz;
        let s = b.solids[i];
        if s.slide != () || s.spin != () || s.whirl != () || s.swing != () { moves.push(#{ thing: i, w: s.w, h: s.h, d: s.d, form: s.form, color: s.color, look: s.look, show: s.show, hang: s.hang, round: s.round }); }
    }
    // Trees and other scenery, on the grass beside the way
    let trees = stand_trees(b, n, ox, oz);
    for t in trees { b.solids.push(#{ form: "can", x: t[0], y: land_high("hole", t[0], t[1]) + 0.6, z: t[1], w: 0.5, h: 1.6, kind: "hard", show: "" }); }
    for w in 0..b.winds.len() { b.winds[w].x += ox; b.winds[w].z += oz; }
    course("hole", n, #{ land: "hole", pull: 20, water: 0.0, skip: 6.5, holes: holes, winds: b.winds, solids: b.solids,
        kinds: #{ fair: #{ slow: 2.7, bounce: 0.42 }, mown: #{ slow: 2.7, bounce: 0.42 }, gate: #{ slow: 2.7, bounce: 0.95 }, rough: #{ slow: 6.0, bounce: 0.3 }, sand: #{ slow: 9.0, bounce: 0.15 }, trap: #{ slow: 13.0, bounce: 0.1 }, ice: #{ slow: 0.45, bounce: 0.4 }, boost: #{ slow: 0.5, bounce: 0.4 }, rail: #{ slow: 2.7, bounce: 0.62 }, plank: #{ slow: 2.4, bounce: 0.4 }, spring: #{ bounce: 1.25, slow: 2.0 }, sticky: #{ sticky: true }, hard: #{ bounce: 0.7 } } });
    let way = [];
    for p in b.way { way.push([p[0] + ox, p[1], p[2] + oz, p[3], p[4], p[5]]); }
    let cup = holes[0]; cup[3] = land_high("hole", cup[0], cup[1]);
    let pipes = [];
    for i in 0..b.pipes.len() { let o = b.outs[i]; pipes.push([holes[i + 1][0], land_high("hole", holes[i + 1][0], holes[i + 1][1]), holes[i + 1][1], o[0] + ox, o[1], o[2] + oz, o[3]]); }
    let tall = []; for t in b.tall { tall.push([t[0] + ox, t[1] + oz, t[2], t[3]]); }
    let gates = []; for t in b.gates { gates.push([t[0] + ox, t[1] + oz, t[2], t[3]]); }
    let extra = []; for t in b.extra { t.x += ox; t.z += oz; extra.push(t); }
    this.now = #{ tee: [way[0][0], land_high("hole", way[0][0], way[0][2] - 1.6), way[0][2] - 1.6], first: 0.0, cup: cup, way: way, long: b.far, wide: wide, deep: deep, land: plan.land, trick: plan.trick, par: plan.par, name: plan.name, moves: moves, pipes: pipes, tall: tall, gates: gates, winds: b.winds };
    this.now.stands = this.stands_by();
    // (What never moves is drawn from this once, as one model)
    this.still = #{ solids: b.solids, trees: trees, extra: extra };
    this.laid = n;
}

/* ---- One step (each of these is called on what's laid so far) ---- */

fn spot(ahead, side) { [this.x + sin(this.h) * ahead + cos(this.h) * side, this.z - cos(this.h) * ahead + sin(this.h) * side] }
// (A patch of land turns the other way than a solid thing)
// Water from here to `long` ahead, for a bridge or a raft to cross, since the grass around the ways would meet under it
fn channel(long) {
    let at = this.spot(long / 2.0, 0.0);
    this.more.push(#{ x: at[0], z: at[1], w: this.w + 9.0, d: long - 0.6, h: -1.2, soft: 0.5, ragged: 0.12, square: true, turn: -this.degrees() });
}
fn degrees() { -this.h * 57.29578 }
fn begin_run() { this.run = [[this.x, this.z, this.y]]; }
fn end_run() {
    if this.run.len() > 1 {
        // (It ends under the wall, not past it)
        let fair = this.run;
        if fair.len() > 1 && this.rail != 0 { let m = fair.len(); for e in [[0, 1], [m - 1, m - 2]] { let a = fair[e[0]]; let c = fair[e[1]]; let long = max(distance(a[0], a[1], c[0], c[1]), 0.01); if long > 1.0 { fair[e[0]] = [a[0] - (a[0] - c[0]) / long * 0.45, a[1] - (a[1] - c[1]) / long * 0.45, a[2]]; } } }
        this.fair.push(#{ way: fair, w: this.w, soft: 0.1, kind: this.kind, ragged: 0.0, flat: true });
        let low = []; for p in this.run { low.push([p[0], p[1], max(p[2] - 0.07, 0.25)]); }
        // (The grass goes a little past both ends)
        let n = low.len();
        for e in [[0, 1], [n - 1, n - 2]] { let a = low[e[0]]; let c = low[e[1]]; let long = max(distance(a[0], a[1], c[0], c[1]), 0.01); low[e[0]] = [a[0] + (a[0] - c[0]) / long * 0.5, a[1] + (a[1] - c[1]) / long * 0.5, a[2]]; }
        this.rough.push(#{ way: low, w: this.w + 3.4, soft: 0.35, kind: "rough", ragged: 0.4, flat: true });
    }
    this.run = [];
}
fn note_edge() { this.edge = [min(this.edge[0], this.x), min(this.edge[1], this.z), max(this.edge[2], this.x), max(this.edge[3], this.z)]; }
fn solid(ahead, side, up, map) {
    let at = this.spot(ahead, side);
    map.x = at[0]; map.z = at[1]; map.y = this.y + up; map.turn = this.degrees() + (map.turn ?? 0.0);
    this.solids.push(map);
}
// A wall between two places, each given as how far to the side and ahead
fn wall(side1, ahead1, side2, ahead2) { let a = this.spot(ahead1, side1); let b = this.spot(ahead2, side2); this.rail_from([a[0], this.y, a[1]], [b[0], this.y, b[1]]); }
fn rail_from(a, b) {
    let long = distance(a[0], a[2], b[0], b[2]);
    if long < 0.05 { return; }
    let parts = max((long / 3.0).round().to_int(), 1);
    let turn = atan(a[0] - b[0], a[2] - b[2]) * 57.29578;
    let tilt = atan(b[1] - a[1], long) * 57.29578;
    for i in 0..parts {
        let t = (i + 0.5) / parts;
        this.solids.push(#{ x: a[0] + (b[0] - a[0]) * t, y: a[1] + (b[1] - a[1]) * t + 0.12, z: a[2] + (b[2] - a[2]) * t, w: 0.34, h: 0.84, d: long / parts + 0.14, round: 0.16, turn: turn, tilt: tilt, kind: "rail", show: "rail" });
    }
}
// Straight on by a little, with walls, once the yaw has turned by `by`
fn go_on(long, rise, by, ground) {
    let h1 = this.h; let h2 = this.h + by; let mid = this.h + by / 2.0;
    let x = this.x; let z = this.z; let y = this.y;
    this.x += sin(mid) * long; this.z -= cos(mid) * long; this.y += rise; this.h = h2; this.far += long;
    this.note_edge();
    if this.fork == 0 { this.way.push([this.x, this.y, this.z, this.far, this.w, ground]); }
    if !ground { return; }
    this.run.push([this.x, this.z, this.y]);
    // (Mown in stripes)
    this.mown += 1;
    if this.kind == "fair" && this.mown % 2 == 0 { this.stripes.push(#{ way: [[x, z], [this.x, this.z]], w: this.w - 0.1, soft: 0.01, kind: "mown", ragged: 0.0, flat: true }); }
    let off = this.w / 2.0 + 0.12;
    if this.rail == 1 || this.rail == 3 { this.rail_from([x - cos(h1) * off, y, z - sin(h1) * off], [this.x - cos(h2) * off, this.y, this.z - sin(h2) * off]); }
    if this.rail >= 2 { this.rail_from([x + cos(h1) * off, y, z + sin(h1) * off], [this.x + cos(h2) * off, this.y, this.z + sin(h2) * off]); }
}

fn step(s) {
    let a = if s.len() > 1 { s[1] } else { 0.0 }; let b = if s.len() > 2 { s[2] } else { 0.0 }; let c = if s.len() > 3 { s[3] } else { 0.0 };
    switch s[0] {
        "f" => { let parts = max((a / 2.6).ceiling().to_int(), 1); for i in 0..parts { this.go_on(a * 1.0 / parts, b * 1.0 / parts, 0.0, true); } }
        "l" | "r" => {
            let way = if s[0] == "l" { -1.0 } else { 1.0 };
            let parts = max((a / 16.0).ceiling().to_int(), 1);
            let by = a * 0.0174533 / parts;
            for i in 0..parts { this.go_on(2.0 * b * sin(by / 2.0), c * 1.0 / parts, by * way, true); }
        }
        "w" => {
            let was = this.w;
            if this.far > 0.0 { this.end_run(); }
            this.w = a * 1.0;
            this.begin_run();
            if this.far > 0.0 && abs(was - this.w) > 0.1 { for side in [-1, 1] { if this.rail == 3 || (side < 0 && this.rail == 1) || (side > 0 && this.rail == 2) { this.wall(side * (was / 2.0 + 0.12), 0.0, side * (this.w / 2.0 + 0.12), 0.0); } } }
            else if this.far == 0.0 { this.solids = []; this.wall(-this.w / 2.0 - 0.12, 0.0, this.w / 2.0 + 0.12, 0.0); }
        }
        "kind" => { this.end_run(); this.kind = a; this.begin_run(); }
        "rail" => { this.rail = a; }
        "gap" => { if this.wet { this.channel(a); } this.end_run(); this.go_on(a * 1.0, b * 1.0, 0.0, false); this.begin_run(); }
        "high" => { this.y += a; this.way[0][1] = this.y; this.begin_run(); this.solids = []; this.wall(-this.w / 2.0 - 0.12, 0.0, this.w / 2.0 + 0.12, 0.0); }
        "side" => { this.end_run(); this.x += cos(this.h) * a; this.z += sin(this.h) * a; this.begin_run(); }
        "drop" => { this.end_run(); this.y -= a; this.begin_run(); }
        "bridge" => {
            let y = this.y; let x = this.x; let z = this.z;
            let w = if s.len() > 3 { c * 1.0 } else { 1.8 };
            let tilt = atan(b * 1.0, a * 1.0) * 57.29578;
            this.channel(a);
            this.solid(a / 2.0, 0.0, b / 2.0 - 0.15, #{ w: w, h: 0.3, d: a + 0.5, tilt: tilt, round: 0.08, kind: "plank", show: "bridge" });
            this.end_run(); this.go_on(a * 1.0, b * 1.0, 0.0, false); this.begin_run();
            // (Whoever is on a bridge can be put back on it)
            this.way[this.way.len() - 1][5] = true;
        }
        "tunnel" => {
            let off = this.w / 2.0 + 0.12;
            this.solid(a / 2.0, 0.0, 1.75, #{ w: this.w + 0.7, h: 0.3, d: a - 0.2, round: 0.14, kind: "hard", show: "roof" });
            for side in [-1, 1] { this.solid(a / 2.0, off * side, 0.9, #{ w: 0.3, h: 1.6, d: a - 0.2, round: 0.1, kind: "rail", show: "roof" }); }
            this.step(["f", a]);
        }
        "boost" => {
            let kind = this.kind;
            this.step(["kind", "boost"]);
            let p = b * 1.0;
            let at = this.spot(a / 2.0, 0.0);
            // (Winds blow in upright boxes, so a slanted one is a little wider than it looks)
            let wide = abs(cos(this.h)) * this.w + abs(sin(this.h)) * a; let deep = abs(sin(this.h)) * this.w + abs(cos(this.h)) * a;
            this.winds.push(#{ x: at[0], y: this.y + 0.3, z: at[1], w: wide, h: 1.0, d: deep, push: [sin(this.h) * p, 0.0, -cos(this.h) * p] });
            for i in 0..(a / 1.0).to_int() { let q = this.spot(i + 0.5, 0.0); this.extra.push(#{ what: "arrow", x: q[0], y: this.y, z: q[1], turn: this.degrees(), i: i }); }
            this.step(["f", a]);
            this.step(["kind", kind]);
        }
        "cup" => { this.cup = this.spot(a, b); }
        "end" => { let off = this.w / 2.0 + 0.12; this.wall(-off, 0.0, off, 0.0); }
        "fork" => {
            // The same from here, and then back
            let keep = [this.x, this.z, this.y, this.h, this.w, this.kind, this.rail, this.far];
            this.end_run(); this.begin_run(); this.fork += 1;
            for t in a { this.step(t); }
            this.end_run(); this.fork -= 1;
            this.x = keep[0]; this.z = keep[1]; this.y = keep[2]; this.h = keep[3]; this.w = keep[4]; this.kind = keep[5]; this.rail = keep[6]; this.far = keep[7];
            this.begin_run();
        }
        "post" => this.solid(a, b, 0.75, #{ form: "can", w: c, h: 2.1, kind: "hard", show: "post" }),
        "bumper" => this.solid(a, b, 0.35, #{ form: "can", w: c, h: 1.1, kind: "spring", show: "bumper" }),
        "block" => this.solid(a, b, s[4] / 2.0 - 0.2, #{ w: c, h: s[4], d: s[5], turn: if s.len() > 6 { s[6] } else { 0.0 }, round: 0.12, kind: "hard", show: "block" }),
        "sticky" => this.solid(a, b, s[4] / 2.0 - 0.2, #{ w: c, h: s[4], d: s[5], turn: if s.len() > 6 { s[6] } else { 0.0 }, round: 0.2, kind: "sticky", show: "sticky" }),
        "mill" => {
            let side = (this.w + 0.7 - 1.7) / 2.0;
            for k in [-1, 1] { this.solid(0.0, k * (0.85 + side / 2.0), 0.55, #{ w: side, h: 1.7, d: 1.6, round: 0.1, kind: "hard", show: "mill" }); }
            this.solid(0.0, 0.0, 2.1, #{ w: this.w + 0.9, h: 1.5, d: 1.8, round: 0.12, kind: "hard", show: "mill" });
            for k in 0..2 { this.solid(-1.15, 0.0, 2.45, #{ w: 0.44, h: 4.7, d: 0.14, roll: k * 90.0, whirl: a, round: 0.05, kind: "hard", show: "sail" }); }
            let at = this.spot(0.0, 0.0);
            this.extra.push(#{ what: "roof", x: at[0], y: this.y + 2.85, z: at[1], turn: this.degrees(), w: this.w + 1.5 });
            this.tall.push([at[0], at[1], this.w / 2.0 + 0.6, 4.4]);
        }
        "bar" => {
            this.solid(a, b, 0.3, #{ w: c, h: 0.5, d: 0.34, spin: s[4], round: 0.16, kind: "hard", show: "bar" });
            this.solid(a, b, 0.45, #{ form: "can", w: 0.55, h: 1.1, kind: "hard", show: "hub" });
        }
        "hammer" => {
            this.solid(a, 0.0, 0.62, #{ w: 1.5, h: 1.0, d: 0.9, swing: 38.0, hang: 4.0, every: b, start: c, round: 0.2, kind: "hard", show: "hammer" });
            let at = this.spot(a, 0.0);
            this.extra.push(#{ what: "frame", x: at[0], y: this.y, z: at[1], turn: this.degrees(), w: this.w });
        }
        "slider" => { let much = s[4]; this.solid(a, b, 0.4, #{ w: c, h: 1.1, d: 0.6, slide: [cos(this.h) * much, 0.0, sin(this.h) * much], every: s[5], start: if s.len() > 6 { s[6] } else { 0.0 }, round: 0.18, kind: "rail", show: "slider" }); }
        "raft" => {
            let long = 2.6; let much = a - long - 0.1;
            this.channel(a);
            this.solid(long / 2.0 + 0.05, 0.0, -0.2, #{ w: if s.len() > 3 { c } else { 3.0 }, h: 0.36, d: long, slide: [sin(this.h) * much, 0.0, -cos(this.h) * much], every: b, round: 0.1, kind: "plank", show: "raft" });
            this.end_run(); this.go_on(a * 1.0, 0.0, 0.0, false); this.begin_run();
        }
        "lift" => {
            this.solid(1.5, 0.0, -0.2, #{ w: 3.2, h: 0.36, d: 2.9, slide: [0.0, a, 0.0], every: b, round: 0.1, kind: "plank", show: "raft" });
            this.end_run(); this.go_on(3.0, a * 1.0, 0.0, false); this.begin_run();
        }
        "gate" => {
            this.solid(a, 0.0, 1.0, #{ w: this.w, h: 1.36, d: 0.5, round: 0.12, kind: "gate", show: "gate" });
            this.gates.push(this.spot(a, 0.0) + [sin(this.h), -cos(this.h)]);
        }
        "mound" => { let at = this.spot(a, b); this.more.push(#{ x: at[0], z: at[1], w: c, d: c, h: this.y + s[4], soft: 1.0, ragged: 0.0 }); }
        "bowl" => { let at = this.spot(a, b); this.more.push(#{ x: at[0], z: at[1], w: c, d: c, h: this.y - s[4], soft: 0.85, ragged: 0.0 }); }
        "sea" => { let at = this.spot(a, b); this.more.push(#{ x: at[0], z: at[1], w: c, d: s[4], h: -1.2, soft: 0.25, ragged: 0.2, square: true, turn: -this.degrees() }); }
        "trap" => { let at = this.spot(a, b); this.more.push(#{ x: at[0], z: at[1], w: c, d: if s.len() > 4 { s[4] } else { c }, h: this.y - 0.1, soft: 0.4, ragged: 0.25, kind: "trap", turn: -this.degrees() }); }
        "pipe" => { this.pipes.push(this.spot(a, b)); }
        "out" => { let at = this.spot(a, b); this.outs.push([at[0], this.y, at[1], this.h + c * 0.0174533]); }
        "fan" => {
            let at = this.spot(a, 0.0); let push = s[4];
            this.winds.push(#{ x: at[0], y: this.y + 1.5, z: at[1], w: c, h: 4.0, d: c, push: [cos(this.h) * push, 0.0, sin(this.h) * push] });
            let p = this.spot(a, -(if push > 0.0 { 1.0 } else { -1.0 }) * (this.w / 2.0 + 1.0));
            this.extra.push(#{ what: "fan", x: p[0], y: this.y, z: p[1], turn: this.degrees() + if push > 0.0 { 90.0 } else { -90.0 } });
        }
        "tree" => { let at = this.spot(a, b); this.trees.push([at[0], at[1], 1.0]); this.solid(a, b, 0.8, #{ form: "can", w: 0.5, h: 2.2, kind: "hard", show: "" }); }
        _ => throw "No step is named " + s[0]
    }
}

// Scenery to both sides of the way, where the ground is dry and nothing else is near
fn stand_trees(b, n, ox, oz) {
    let all = [];
    for t in b.trees { all.push([t[0] + ox, t[1] + oz, 1.0, 0]); }
    let k = 0;
    for p in b.way {
        for side in [-1, 1] {
            k += 1;
            if all.len() > 34 { break; }
            let l = luck(k * 17 + n * 31);
            let off = p[4] / 2.0 + 1.25 + luck(k * 5 + n) * 1.3;
            let a = l * 6.28;
            let x = p[0] + sin(a) * 0.6 + off * side * cos(p[3]); let z = p[2] + off * side * sin(a) * 0.7 + cos(a);
            let free = land_kind("hole", x + ox, z + oz) == "rough" && land_high("hole", x + ox, z + oz) > 0.2;
            for q in b.way { if free && distance(x, z, q[0], q[2]) < q[4] / 2.0 + 0.95 { free = false; } }
            for i in 1..b.way.len() { if !free { break; } let u = b.way[i - 1]; let v = b.way[i]; for t in [0.25, 0.5, 0.75] { if distance(x, z, u[0] + (v[0] - u[0]) * t, u[2] + (v[2] - u[2]) * t) < u[4] / 2.0 + 0.95 { free = false; } } }
            for q in all { if distance(q[0], q[1], x + ox, z + oz) < 1.7 { free = false; } }
            for q in b.solids { if free && distance(q.x, q.z, x + ox, z + oz) < 0.9 { free = false; } }
            if free { all.push([x + ox, z + oz, 0.55 + luck(k * 3 + n) * 0.45, k]); }
        }
    }
    all
}

// Small islands around the cup with a bench each, for those who watch: [x, z, turn], first behind it, where the water has room.
// (Beside the way they'd be rolled into, and a goo that comes this far is wet already)
fn stands_by() {
    let now = this.now; let cup = now.cup; let way = now.way; let a = way[way.len() - 1]; let c = way[max(way.len() - 4, 0)]; let all = [];
    let from = atan(a[0] - c[0], a[2] - c[2]);
    for off in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4] {
        for k in 0..12 {
            let far = 5.0 + k * 0.5; let h = from + off; let x = cup[0] + sin(h) * far; let z = cup[1] + cos(h) * far; let free = land_high("hole", x, z) < 0.0;
            for i in 0..10 { if free && land_high("hole", x + sin(i * 0.628) * 2.7, z + cos(i * 0.628) * 2.7) > -0.05 { free = false; } }
            for q in way { if free && distance(q[0], q[2], x, z) < q[4] / 2.0 + 3.0 { free = false; } }
            for q in all { if distance(q[0], q[1], x, z) < 5.4 { free = false; } }
            if free { all.push([x, z, h * 57.29578 + 180.0]); break; }
        }
        if all.len() > 1 { break; }
    }
    all
}

/* ---- Where the ball is along the way ---- */

// The closest part of the way to a place, as [how far along, x, y, z, how far off, whether there's ground]
fn on_way(x, z) { this.on_way(x, z, 9999.0) }
fn on_way(x, z, most) {
    let way = this.now.way;
    let best = [0.0, way[0][0], way[0][1], way[0][2], 9999.0, true];
    for i in 1..way.len() {
        let a = way[i - 1]; let c = way[i];
        if a[3] > most { break; }
        let dx = c[0] - a[0]; let dz = c[2] - a[2];
        let t = limit(((x - a[0]) * dx + (z - a[2]) * dz) / max(dx * dx + dz * dz, 0.0001), 0.0, 1.0);
        let px = a[0] + dx * t; let pz = a[2] + dz * t;
        let off = distance(px, pz, x, z);
        if off < best[4] { best = [a[3] + (c[3] - a[3]) * t, px, a[1] + (c[1] - a[1]) * t, pz, off, c[5]]; }
    }
    best
}
// The place so far along the way, and whether there's ground
fn way_at(far) {
    let way = this.now.way;
    for i in 1..way.len() { let a = way[i - 1]; let c = way[i]; if c[3] >= far { let t = limit((far - a[3]) / max(c[3] - a[3], 0.001), 0.0, 1.0); return [a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t, a[2] + (c[2] - a[2]) * t, c[5]]; } }
    let c = way[way.len() - 1]; [c[0], c[1], c[2], c[5]]
}
// How far there still is to go, along the way
fn left_from(x, z) {
    let cup = this.now.cup;
    let straight = distance(x, z, cup[0], cup[1]);
    let at = this.on_way(x, z);
    let end = this.on_way(cup[0], cup[1]);
    if end[0] - at[0] < 4.0 { straight } else { end[0] - at[0] + at[4] * 0.5 }
}
// Which way to look for the next shot: to the cup when it's near, or to where the way bends
fn best_yaw(x, z) {
    let cup = this.now.cup;
    if distance(x, z, cup[0], cup[1]) < 7.0 { return atan(cup[0] - x, z - cup[1]); }
    let at = this.on_way(x, z);
    let to = at[0] + 6.0;
    let way = this.now.way;
    for i in 1..way.len() { let a = way[i - 1]; let c = way[i]; if c[3] >= to { let t = (to - a[3]) / max(c[3] - a[3], 0.001); return atan(a[0] + (c[0] - a[0]) * t - x, z - a[2] - (c[2] - a[2]) * t); } }
    atan(cup[0] - x, z - cup[1])
}

/* ---- Playing ---- */

fn me() { this.goos[this.turn] }
fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.sling != () && !demo() && fingers().len() == 0 { this.sling = (); }
    // (First of all, since a demo and a moment of thought return early)
    this.turn_coins(min(seconds, 0.05));
    if demo() && this.demo_frame(min(seconds, 0.05)) { return true; }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    this.lay_out();
    if this.talk_frame(seconds) { this.time += seconds; this.move_view(seconds); return true; }
    if this.phase == "think" { this.think_on(); return true; }
    let step = min(seconds, 0.05);
    this.time += step;
    switch this.phase {
        "fly" => { this.came += step; if this.came > this.fly_long() { this.begin_turn(); } }
        "aim" => this.aim_on(step),
        "roll" => this.roll_on(step),
        "back" => { this.wait -= step; if this.wait <= 0.0 { this.come_back(); } }
        "sink" => { this.rolling = roll(this.rolling, "hole", this.time, step); this.wait -= step; if this.wait <= 0.0 { this.sunk(); } }
        _ => {}
    }
    this.move_view(step);
    true
}

// Whoever waits lies flat on the ground as a coin, out of the way, and springs up again for their turn. 1 is a coin, 0 a goo
fn coin_of(p) { this.goos[p].coin ?? if p == this.turn { 0.0 } else { 1.0 } }
fn turn_coins(seconds) {
    for p in 0..this.goos.len() {
        let coin = this.coin_of(p);
        this.goos[p].coin = if p == this.turn { max(coin - seconds * 2.2, 0.0) } else { min(coin + seconds * 2.2, 1.0) };
    }
}

fn fly_long() { min(1.2 + this.now.long * 0.045, 4.0) }

fn begin_turn() {
    this.phase = "aim"; this.sling = (); this.tricked = false; this.trick_time = 0.0; this.rolling = []; this.helped = false; this.high = false;
    let b = this.me().ball;
    this.yaw = if b.held != () && b.ny < 0.6 { atan(b.nx, -b.nz) } else { this.best_yaw(b.x, b.z) };
    if this.trek.level <= 18 { this.tell("trick " + this.now.trick); }
}

fn aim_on(seconds) {
    // It may be riding on something, or be swept away
    let balls = roll([this.me().ball], "hole", this.time, seconds);
    this.goos[this.turn].ball = balls[0];
    if balls[0].wet { this.phase = "back"; this.wait = 0.8; this.splash(balls[0]); return; }
    if balls[0].hole >= 0 { this.rolling = balls; this.fall_in(0); return; }
    let turn = 0.0;
    if held("ArrowLeft") || held("a") || pressing("left") { turn -= 1.0; }
    if held("ArrowRight") || held("d") || pressing("right") { turn += 1.0; }
    if turn != 0.0 { this.turning = min((this.turning ?? 0.0) + seconds * 2.2, 1.7); this.yaw += turn * (0.25 + this.turning) * seconds; if this.sling != () { this.sling[2] += turn * (0.25 + this.turning) * seconds; } } else { this.turning = 0.0; }
    let more = 0.0;
    if held("ArrowUp") || held("w") { more += 1.0; }
    if held("ArrowDown") || held("s") { more -= 1.0; }
    if more != 0.0 { this.keys = true; this.power = limit(this.power + more * 0.55 * seconds, 0.06, 1.0); }
    if turn != 0.0 && !pressing("left") && !pressing("right") { this.keys = true; }
    if this.sling != () {
        // Pulled far to a side, the view comes round
        let off = this.sling[3];
        let over = if off > 0.6 { off - 0.6 } else if off < -0.6 { off + 0.6 } else { 0.0 };
        if over != 0.0 { this.sling[2] += limit(over, -1.1, 1.1) * 1.5 * seconds; }
        this.yaw = this.sling[2] + off;
    }
}

fn shot_speed(power) { 1.6 + 15.4 * power * (0.45 + 0.55 * power) }
// The ball as it leaves, sent one way
fn sent(ball, yaw, power) {
    let v = shot_speed(power);
    ball.vx = sin(yaw) * v; ball.vz = -cos(yaw) * v; ball.vy = 0.0;
    // From a wall or a slope it clings to, it jumps
    if ball.held != () { ball.vy = if ball.ny < 0.8 { 1.5 + v * 0.42 } else { 0.0 }; ball.x += ball.nx * 0.03; ball.y += ball.ny * 0.03; ball.z += ball.nz * 0.03; }
    ball.held = (); ball.rest = false; ball.wet = false; ball.sticky = false; ball.skips = 0;
    ball
}

fn shoot() {
    if this.phase != "aim" { return; }
    let t = this.turn;
    let b = this.me().ball;
    this.goos[t].from = [b.x, b.y, b.z];
    this.goos[t].strokes += 1;
    this.rolling = [this.sent(b, this.yaw, this.power)];
    this.phase = "roll"; this.sling = (); this.tricked = false; this.trick_time = 0.0; this.rolled = 0.0; this.dry = [b.x, b.z]; this.went = 0.0; this.high = false;
    sound(if this.power > 0.6 { "hit" } else { "putt" });
    if this.ducks() { this.rolling = tricked(this.rolling, "flat"); this.tricked = true; this.trick_time = trick_long("flat"); }
}
// Right by a gate there's no room to roll and flatten, so it's flat from the start
fn ducks() {
    let b = this.me().ball;
    for g in this.now.gates { if distance(g[0], g[1], b.x, b.z) < 2.6 { return true; } }
    false
}

fn roll_on(seconds) {
    this.rolled += seconds;
    // What it can do as a goo lasts for a moment
    if this.trick_time > 0.0 {
        this.trick_time -= seconds;
        if this.trick_time <= 0.0 { this.end_trick(); }
    }
    let was = this.rolling;
    this.rolling = roll(this.rolling, "hole", this.time, seconds);
    let still = true;
    for i in 0..this.rolling.len() {
        let b = this.rolling[i];
        this.went += distance(b.x, b.z, was[i].x, was[i].z) * 115.0;
        if b.hit > 1.6 && b.touch != "hole" {
            sound(switch b.touch { "spring" => "boing", "rail" | "hard" | "gate" => "bonk", "water" => "skip", "sticky" => "stick", _ => "thud" });
            if b.touch == "spring" { this.at_ball(b, "burst"); }
            if b.touch == "water" { this.at_ball(b, "drops"); }
        }
        if b.held != () && was[i].held == () { if b.hit <= 1.6 { sound("stick"); } this.at_ball(b, "burst"); }
        if b.hole == 0 { this.fall_in(i); return; }
        if b.hole > 0 && b.y < this.now.pipes[b.hole - 1][1] - 1.3 { this.through_pipe(i, b.hole - 1); still = false; continue; }
        if b.wet {
            if !was[i].wet { this.splash(b); }
            continue;
        }
        if b.on && !on_rough(b) { this.dry = [b.x, b.z]; }
        // After so long, it holds on wherever it is
        if this.rolled > 13.0 && b.held == () { this.rolling[i].sticky = true; }
        if !b.rest || this.trick_time > 0.0 { still = false; }
        if b.x < 0.5 || b.z < 0.5 || b.x > this.now.wide - 0.5 || b.z > this.now.deep - 0.5 { this.rolling[i].wet = true; }
    }
    if !still { return; }
    // Of two, the one that did best goes on
    let best = -1;
    for i in 0..this.rolling.len() { if !this.rolling[i].wet && (best < 0 || this.left_from(this.rolling[i].x, this.rolling[i].z) < this.left_from(this.rolling[best].x, this.rolling[best].z)) { best = i; } }
    // (Out over the wall, it comes back beside where it left)
    if best < 0 || on_rough(this.rolling[best]) { this.phase = "back"; this.wait = if best < 0 { 0.7 } else { 0.4 }; return; }
    this.goos[this.turn].ball = this.rolling[best];
    this.next_turn();
}

fn on_rough(b) { b.thing == -2 && land_kind("hole", b.x, b.z) == "rough" }

fn next_turn() {
    if this.players == 2 && !this.goos[1 - this.turn].done { this.turn = 1 - this.turn; }
    this.begin_turn();
}

// Out of the water, beside where it went in
fn come_back() {
    let g = this.me();
    let far = this.on_way(this.dry[0], this.dry[1])[0];
    let spot = (); let high = 0.0;
    // (Back from the edge, to where there's ground all around)
    for k in 0..14 {
        let at = this.way_at(far - 0.3 - k * 0.5);
        if !at[3] || spot != () { continue; }
        if land_high("hole", at[0], at[2]) > 0.3 && land_high("hole", at[0], at[2]) > at[1] - 0.4 { spot = [at[0], at[2]]; high = at[1]; }
    }
    // (A second time from the same place, it goes back to where the shot began)
    if spot == () || (this.back != () && distance(this.back[0], this.back[1], spot[0], spot[1]) < 0.4) { spot = [g.from[0], g.from[2]]; high = g.from[1]; }
    this.back = spot;
    let b = this.new_ball([spot[0], max(land_high("hole", spot[0], spot[1]), high - 0.1), spot[1]]);
    // (It holds on, so it never rolls straight back in)
    b.sticky = true; b.y += 0.05;
    this.goos[this.turn].ball = b;
    sound("back");
    this.next_turn();
}

fn splash(b) { sound("splash"); this.at_ball(b, "drops"); }
fn at_ball(b, what) { this.look_at_it(); let at = on_screen(b.x, b.y, b.z); if at != () && at.far > 0.5 { if what == "drops" { burst(at.x, at.y, "splash", 16); } else { burst(at.x, at.y, ["hero", "second"][this.turn], 10); } } }

fn through_pipe(i, k) {
    let p = this.now.pipes[k];
    let b = this.rolling[i];
    let v = max(distance(0, 0, b.vx, b.vz), 6.0);
    b.x = p[3]; b.y = p[4] + 0.75; b.z = p[5]; b.vx = sin(p[6]) * v; b.vz = -cos(p[6]) * v; b.vy = 1.0; b.hole = -1; b.on = false;
    this.rolling[i] = b;
    sound("pipe");
    this.pipe_yaw = p[6];
}

fn fall_in(i) {
    let b = this.rolling[i];
    this.rolling = [b];
    this.goos[this.turn].ball = b; this.goos[this.turn].done = true;
    this.phase = "sink"; this.wait = 1.5;
    // (Kept at once, so leaving before the end card doesn't lose it)
    if this.players == 1 || this.goos[1 - this.turn].done { this.keep_hole(); }
    this.look_at_it();
    let at = on_screen(this.now.cup[0], this.now.cup[3] + 0.3, this.now.cup[1]);
    if at != () { burst(at.x, at.y, "gold", 26); burst(at.x, at.y, ["hero", "second"][this.turn], 20); }
    let n = this.me().strokes;
    rise(if n == 1 { "Hole in one!" } else { "In, with " + n + "!" }, 0.5, 0.5, 0.1, "light");
    sound("cup"); sound("cheer");
}
fn stars_for(n) { let par = this.now.par; if n <= par { 3 } else if n <= par + 2 { 2 } else { 1 } }

fn sunk() {
    if this.players == 2 && !this.goos[1 - this.turn].done { this.next_turn(); return; }
    this.finish_hole();
}
fn keep_hole() {
    let n = this.goos[0].strokes;
    if this.players == 2 { for p in 0..2 { this.sums[p] += this.goos[p].strokes; } n = min(n, this.goos[1].strokes); }
    let won = if this.goos[0].done || this.players == 2 { this.stars_for(n) } else { 1 };
    this.won = won;
    let i = this.trek.level - 1;
    while this.best.len() <= i { this.best.push(0); }
    if this.goos[0].done || this.players == 2 { if this.best[i] == 0 || n < this.best[i] { this.best[i] = n; } }
    this.trek_won(won);
}
fn finish_hole() {
    // (Once the last goo is in it's kept already, and here for whoever goes on without that)
    if this.phase != "sink" { this.keep_hole(); }
    this.trek.screen = "end"; this.phase = "done";
    sound("win");
    if this.trek.level == 18 { this.tell("end"); }
}
// After a good many tries, it's fine to go on
fn may_go_on() { this.players == 1 && this.phase == "aim" && this.goos[0].strokes >= this.now.par + 5 }

/* ---- What only a goo can do ---- */

fn trick_name() { switch this.now.trick { "cling" => "Cling", "hop" => "Hop", "split" => "Split", "flat" => "Flatten", _ => "Puff up" } }
fn trick_sign() { switch this.now.trick { "cling" => "drop", "hop" => "arrow", "split" => "flower", "flat" => "leaf", _ => "cloud" } }
fn do_trick() {
    if this.phase != "roll" || this.tricked || this.rolled < 0.08 { return false; }
    this.tricked = true;
    this.rolling = tricked(this.rolling, this.now.trick);
    this.trick_time = trick_long(this.now.trick);
    sound(this.now.trick);
    this.at_ball(this.rolling[0], "burst");
    true
}
fn trick_long(trick) { switch trick { "flat" => 1.7, "puff" => 2.2, _ => 0.0 } }
// The ball, or two, once it does its trick
fn tricked(balls, trick) {
    let b = balls[0];
    switch trick {
        "cling" => { b.sticky = true; }
        "hop" => { b.vy = max(b.vy, 0.0) + 6.6; b.on = false; }
        "flat" => { b.size = 0.24; if b.on { b.y -= 0.16; } }
        "puff" => { b.size = 0.8; b.y += 0.12; b.light = 0.2; b.vy = max(b.vy, 0.0) + 2.9; b.on = false; }
        "split" => {
            let two = [];
            for way in [-0.34, 0.34] { let c = b; c.vx = b.vx * cos(way) - b.vz * sin(way); c.vz = b.vz * cos(way) + b.vx * sin(way); c.size = 0.46; two.push(c); }
            return two;
        }
        _ => {}
    }
    [b]
}
fn end_trick() {
    let b = this.rolling[0];
    if b.size < ball_size() {
        // (It stays flat until it's out from under)
        for g in this.now.gates {
            let along = (b.x - g[0]) * g[2] + (b.z - g[1]) * g[3];
            let aside = abs((b.x - g[0]) * g[3] - (b.z - g[1]) * g[2]);
            if abs(along) < 0.62 && aside < 3.0 {
                // (When it has stopped there, it wriggles out)
                if distance(0, 0, b.vx, b.vz) < 1.5 { let way = if along < 0.0 && b.vx * g[2] + b.vz * g[3] <= 0.0 { -1.0 } else { 1.0 }; b.vx = g[2] * way * 2.5; b.vz = g[3] * way * 2.5; b.rest = false; this.rolling[0] = b; }
                this.trick_time = 0.1; return;
            }
        }
        b.y += 0.16;
    }
    b.size = ball_size(); b.light = 1.0;
    this.rolling[0] = b;
}

/* ---- Dimple works out a shot ---- */
// Every way and strength is rolled out as it would go, a few at a time, and the best is lined up. The scene waits meanwhile.

fn begin_think() { this.phase = "think"; this.think = #{ at: 0, step: 0, best: (), list: this.tries() }; }
// Where to try: around the way ahead, and around the cup
fn tries() {
    let b = this.me().ball;
    let mid = this.best_yaw(b.x, b.z);
    let cup = atan(this.now.cup[0] - b.x, b.z - this.now.cup[1]);
    let all = [];
    for k in 0..17 { let n = (k + 1) / 2; let off = (if n < 4 { n * 0.075 } else { 0.225 + (n - 3) * 0.17 }) * (if k % 2 == 0 { 1.0 } else { -1.0 }); for p in 1..9 { all.push([mid + off, p / 8.0]); if abs(atan(sin(mid - cup), cos(mid - cup))) > 0.2 && k < 7 { all.push([cup + off, p / 8.0]); } } }
    all
}
// What comes of a shot: how much there'd be left to go, below 0 when it goes in
fn try_shot(yaw, power) {
    let b = this.me().ball;
    if this.ducks() { return this.try_trick(yaw, power, 0.0); }
    let end = roll_ahead(this.sent(b, yaw, power), "hole", this.think.at_time ?? this.time, 10.0, 0.08);
    this.worth(end)
}
fn worth(end) {
    if end.hole == 0 { return -10.0 + end.took * 0.1; }
    if end.hole > 0 { let p = this.now.pipes[end.hole - 1]; return this.left_from(p[3] + sin(p[6]) * 4.0, p[5] - cos(p[6]) * 4.0); }
    if end.wet || on_rough(end) { return this.left_from(end.x, end.z) + 9.0; }
    this.left_from(end.x, end.z)
}
// The same with the hole's trick, done so long after it leaves
fn try_trick(yaw, power, tap) {
    let trick = this.now.trick;
    let first = this.sent(this.me().ball, yaw, power);
    let time = this.think.at_time ?? this.time;
    if tap > 0.0 {
        first = roll_ahead(first, "hole", time, tap, 0.04);
        if first.rest || first.hole >= 0 { return 999.0; }
        first.points = ();
        time += first.took;
    }
    let best = 999.0;
    for b in tricked([first], trick) {
        let long = trick_long(trick);
        if long > 0.0 {
            b = roll_ahead(b, "hole", time, long, 0.04);
            if b.rest || b.hole >= 0 { return this.worth(b); }
            if b.size < ball_size() { b.y += 0.16; }
            b.size = ball_size(); b.light = 1.0;
            time += b.took;
        }
        best = min(best, this.worth(roll_ahead(b, "hole", time, 9.0, 0.08)));
    }
    best
}
fn think_on() {
    let t = this.think;
    for i in 0..(if t.step == 1 { 5 } else { 10 }) {
        if t.at >= t.list.len() { break; }
        let shot = t.list[t.at];
        t.at += 1;
        let left = if shot.len() > 2 { this.try_trick(shot[0], shot[1], shot[2]) } else { this.try_shot(shot[0], shot[1]) };
        if t.best == () || left < t.best[1] { t.best = [shot, left]; }
        if shot.len() > 2 && (t.trick == () || left < t.trick[1]) { t.trick = [shot, left]; }
        if left < 0.0 && t.step < 2 { t.at = t.list.len(); }
    }
    if t.at >= t.list.len() && t.step < 2 {
        t.step += 1;
        if t.step == 1 && (t.best[1] >= 0.0 || t.show == true) && !this.ducks() {
            // Nothing goes in by itself (or a demo wants to show it), so there's the trick
            let b = this.me().ball;
            let mid = this.best_yaw(b.x, b.z);
            for off in [0.0, t.best[0][0] - mid, 0.12, -0.12, atan(this.now.cup[0] - b.x, b.z - this.now.cup[1]) - mid] { for p in [0.45, 0.65, 0.82, 1.0] { for tap in [0.12, 0.25, 0.5, 0.8, 1.2, 1.7] { t.list.push([mid + off, p, tap]); } } }
            // (Clinging does most late on, so a demo looks further for a place to)
            if t.show == true && this.now.trick == "cling" { for off in [0.0, t.best[0][0] - mid] { for p in [0.45, 0.65, 0.82, 1.0] { for tap in [2.2, 2.8, 3.4] { t.list.push([mid + off, p, tap]); } } } }
        } else {
            // (A demo takes the trick whenever it does about as well)
            if t.show == true && t.trick != () && t.trick[1] <= t.best[1] + (if this.now.trick == "cling" { 3.0 } else { 1.0 }) { t.best = t.trick; }
            // Then a little to each side of the best
            t.step = 2;
            let b = t.best[0];
            for a in [-0.03, 0.0, 0.03] { for p in [-0.05, 0.0, 0.05] { if b.len() > 2 { for m in [-0.1, 0.0, 0.1] { t.list.push([b[0] + a, limit(b[1] + p, 0.05, 1.0), max(b[2] + m, 0.12)]); } } else { t.list.push([b[0] + a, limit(b[1] + p, 0.05, 1.0)]); } } }
        }
    }
    this.think = t;
    if t.at < t.list.len() { return; }
    let shot = t.best[0];
    this.yaw = shot[0]; this.power = shot[1]; this.tap = if shot.len() > 2 { shot[2] } else { 0.0 };
    this.think = (); this.phase = "aim";
    if t.hidden == true { return; }
    this.helped = true; this.keys = true;
    sound("idea");
}

/* ---- A demo: it plays by itself, as an ordinary player would ---- */
// Moving things are where they'll be when the ball leaves, so a shot is worked out for that moment (`at_time`) while the pause
// before it goes by, then pulled back for all to see and let go right then.

// How long a demo takes to line a shot up: the view swings to it, and the pull builds
fn draw_long() { 2.8 }
// Every fifth hole is for two, starting with the second
fn demo_players(n) { if n % 5 == 2 { 2 } else { 1 } }

// True when the frame is all dealt with here
fn demo_frame(seconds) {
    if this.auto == () {
        this.auto = #{ stage: "", t: 0.0, on: "", tricked_on: -1 };
        // (It starts past the hole the player would open next, so as not to give it away)
        this.trek.reached += 1; this.trek.screen = "map";
    }
    let screen = if this.talking() { "talk" + this.said } else { this.trek.screen };
    if this.auto.on != screen { this.auto.on = screen; this.auto.t = 0.0; this.auto.step = 0; this.auto.stage = ""; }
    this.auto.t += seconds;
    if this.talking() {
        this.time += seconds; if this.trek.screen == "play" { this.lay_out(); this.move_view(seconds); }
        if this.auto.t > 2.2 { this.go_on(); }
        return true;
    }
    if this.trek.screen == "map" { this.time += seconds; this.demo_map(); return true; }
    if this.trek.screen == "end" {
        this.time += seconds;
        if this.auto.t > 3.0 { this.on_spot(if this.demo_players(this.trek.level + 1) != this.players { "map" } else { "on" }); }
        return true;
    }
    this.lay_out();
    if this.phase == "think" { return false; }
    // (The view follows the aim as it's lined up)
    if this.phase == "aim" { this.demo_aim(seconds); if this.phase == "aim" { this.move_view(seconds); } return true; }
    this.auto.stage = "";
    if this.phase == "roll" && this.tap > 0.0 && !this.tricked && this.rolled >= this.tap - seconds / 2.0 { if this.do_trick() { this.auto.did = this.now.trick; } }
    false
}

// A look at the pages on either side, how many are playing, and on to the next hole
fn demo_map() {
    if this.auto.t < 1.0 { return; }
    this.auto.t = 0.0;
    let step = this.auto.step;
    this.auto.step += 1;
    let last = journey().pages.len() - 1;
    let want = this.demo_players(this.trek.reached);
    switch step {
        0 => { this.on_spot(if this.trek.page < last { "after" } else { "before" }); }
        1 => { this.trek.page = trek_page(this.trek.reached); sound("tap"); }
        2 => { if want != this.players { this.on_spot(if want == 2 { "two" } else { "one" }); } }
        _ => { this.on_spot("play"); }
    }
}

fn demo_aim(seconds) {
    let n = this.trek.level;
    let first = this.me().strokes == 0 && this.turn == 0;
    if this.auto.stage == "" {
        // (A hole that just won't go is left, as a player can)
        if this.may_go_on() { this.on_spot("leave"); return; }
        if this.me().strokes >= this.now.par + 8 { this.finish_hole(); return; }
        this.sling = (); this.think = (); this.keys = false; this.helped = false; this.tap = 0.0;
        this.auto.t = 0.0; this.auto.ponder = this.demo_ponder(0.6);
        this.auto.stage = if first && n % 2 == 1 { this.high = true; "look" } else { "pause" };
    }
    let stage = this.auto.stage;
    // On what rides or swings along, the scene waits, as it does for Dimple
    let held_on = this.me().ball.thing;
    let riding = this.now.moves.some(|m| m.thing == held_on);
    let stop_at = if stage == "look" || stage == "pause" || this.auto.when == () { this.time + seconds } else if riding { this.time } else if this.think != () { max(this.time, this.auto.when - this.draw_long()) } else { this.auto.when };
    let step = max(0.0, min(seconds, stop_at - this.time));
    this.time += step;
    this.aim_on(step);
    if this.phase != "aim" { this.auto.stage = ""; this.sling = (); return; }
    switch stage {
        "look" => { if this.auto.t > 2.0 { this.high = false; this.auto.stage = "pause"; this.auto.t = 0.0; } }
        "pause" => {
            if this.auto.t > this.auto.ponder {
                let dimple = first && n % 4 == 3;
                this.high = false;
                this.auto.facing = this.yaw; this.auto.to = (); this.auto.dimple = dimple;
                if dimple { this.on_spot("help"); } else { this.begin_think(); this.phase = "aim"; this.think.hidden = true; }
                this.auto.when = this.time + this.draw_long() + if dimple { 2.0 } else { 1.2 };
                this.think.at_time = if riding { this.time } else { this.auto.when };
                this.think.show = this.auto.tricked_on != n;
                this.auto.stage = "plan"; this.auto.t = 0.0;
            }
        }
        "plan" => {
            if this.think != () {
                this.think_on();
                // (The view stays where it was until the shot is lined up, so it's seen to be)
                if this.think == () && !this.auto.dimple { this.auto.to = [this.yaw, this.power]; this.yaw = this.auto.facing; }
            }
            else if riding || this.time >= this.auto.when - this.draw_long() - 0.001 {
                // The hand isn't quite what was worked out, and now and then it's well off
                let wide = if this.demo_slips(0.3) { 2.2 } else { 1.0 };
                let to = this.auto.to ?? [this.yaw, this.power];
                this.auto.yaw = to[0] + this.demo_off(0.16 * wide); this.auto.power = limit(to[1] + this.demo_off(0.27 * wide), 0.05, 1.0);
                this.auto.facing = this.yaw;
                if this.tap > 0.0 { this.tap = max(this.tap + this.demo_off(0.1), 0.12); }
                this.auto.stage = "draw"; this.auto.t = 0.0; this.keys = false;
                if this.tap > 0.0 { this.auto.tricked_on = n; }
            }
        }
        "draw" => {
            // A light pull shows the way while the view swings to it, and past, and back. Then the strength builds
            let x = 0.5; let y = view_height() * 0.55;
            let power = if this.auto.t < 1.5 { 0.03 + 0.22 * limit(this.auto.t / 0.3, 0.0, 1.0) } else { built_up(0.25, this.auto.power, (this.auto.t - 1.5) / 1.0) };
            let off = this.auto.yaw - this.auto.facing;
            let side = if (this.trek.level + this.me().strokes) % 2 == 0 { 0.32 } else { -0.32 };
            let yaw = lined_up(this.auto.facing, this.auto.facing + atan(sin(off), cos(off)), side, this.auto.t / 2.0);
            let far = 0.03 + power * 0.33;
            this.power = power; this.yaw = yaw;
            this.sling = [x, y, yaw, 0.0, far, x, y + far];
            if this.auto.t >= this.draw_long() && (riding || this.time >= this.auto.when - 0.001) {
                this.power = this.auto.power; this.yaw = this.auto.yaw; this.sling = (); this.auto.stage = "";
                this.shoot();
            }
        }
        _ => {}
    }
}

/* ---- The view ---- */

fn move_view(seconds) {
    let b = if this.phase == "roll" || this.phase == "sink" { this.rolling[0] } else { this.me().ball };
    let part = min(seconds * 7.0, 1.0);
    if this.phase != "back" { this.look[0] += (b.x - this.look[0]) * part; this.look[1] += (max(b.y, -0.2) - this.look[1]) * min(seconds * 4.0, 1.0); this.look[2] += (b.z - this.look[2]) * part; }
    let to = this.yaw;
    let pace = 3.2;
    if this.sling != () { to = this.sling[2]; pace = 9.0; }
    if this.phase == "roll" && distance(0, 0, b.vx, b.vz) > 2.5 {
        // It comes round when the ball goes another way, but not for every bounce
        let v = atan(b.vx, -b.vz); let off = atan(sin(v - this.cam), cos(v - this.cam));
        to = if this.pipe_yaw != () { this.pipe_yaw } else if abs(off) < 2.2 { this.cam + off } else { this.cam }; pace = 1.1;
    } else if this.phase == "roll" || this.phase == "sink" { to = this.cam; }
    if this.phase == "aim" { this.pipe_yaw = (); }
    let d = atan(sin(to - this.cam), cos(to - this.cam));
    this.cam += d * min(seconds * pace, 1.0);
    // Higher up when something tall is in the way
    let want = 0.0;
    let back = [this.look[0] - sin(this.cam) * 3.6, this.look[2] + cos(this.cam) * 3.6];
    for t in this.now.tall { if distance(t[0], t[1], back[0], back[1]) < t[2] + 3.4 { want = 1.0; } }
    this.over = (this.over ?? 0.0) + (want - (this.over ?? 0.0)) * min(seconds * 2.5, 1.0);
}

fn look_at_it() {
    let now = this.now;
    if this.high {
        let long = max(now.wide - 14.0, (now.deep - 14.0) * 0.62) + 4.0;
        let h = long * 1.02;
        camera(now.wide / 2.0, h, now.deep / 2.0 + h * 0.42, now.wide / 2.0, 0.0, now.deep / 2.0 + 0.6, 52);
        return;
    }
    let at = this.look; let yaw = this.cam;
    let far = 6.0; let up = 4.2; let on = 2.9;
    if this.phase == "fly" {
        // From the cup back to the tee
        let t = limit(this.came / this.fly_long(), 0.0, 1.0); t = t * t * (3.0 - 2.0 * t);
        let way = now.way;
        let to = this.on_way(now.cup[0], now.cup[1])[0] * (1.0 - t);
        for i in 1..way.len() { let a = way[i - 1]; let c = way[i]; if c[3] >= to { let k = (to - a[3]) / max(c[3] - a[3], 0.001); at = [a[0] + (c[0] - a[0]) * k, a[1] + (c[1] - a[1]) * k, a[2] + (c[2] - a[2]) * k]; break; } }
        let lift = sin(min(t * 1.02, 1.0) * 3.1416) * 5.0 + (1.0 - t) * 2.0;
        far += lift * 0.7; up += lift;
        let t2 = now.tee; at = [at[0] + (t2[0] - at[0]) * t * t, at[1] + (t2[1] - at[1]) * t, at[2] + (t2[2] - at[2]) * t * t];
    }
    let more = this.over ?? 0.0;
    up += more * 3.6; far -= more * 1.0;
    let x = at[0] - sin(yaw) * far; let z = at[2] + cos(yaw) * far;
    let floor = land_high("hole", x, z) + 1.6;
    camera(x, max(at[1] + up, floor), z, at[0] + sin(yaw) * on, at[1] + 0.1, at[2] - cos(yaw) * on, 52);
}

/* ---- Pressing things ---- */


fn spots() {
    let h = view_height();
    if this.trek.screen == "map" {
        if this.talking() { return talk_spots(); }
        let all = this.trek_spots();
        all.push(#{ id: "one", x: 0.05, y: h - 0.3, w: 0.44, h: 0.11, label: "One player" });
        all.push(#{ id: "two", x: 0.51, y: h - 0.3, w: 0.44, h: 0.11, label: "Two players, taking turns" });
        return all;
    }
    if this.talking() { return talk_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.phase == "fly" { return []; }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    if this.phase == "aim" {
        all.push(#{ id: "view", x: 0.85, y: 0.13, w: 0.12, h: 0.12, label: "See the whole hole" });
        all.push(#{ id: "help", x: 0.85, y: 0.27, w: 0.12, h: 0.12, label: "Dimple lines up a shot" });
        if !this.high {
            all.push(#{ id: "left", x: 0.03, y: h - 0.17, w: 0.15, h: 0.14, hold: true, label: "Turn the view left" });
            all.push(#{ id: "right", x: 0.82, y: h - 0.17, w: 0.15, h: 0.14, hold: true, label: "Turn the view right" });
            if this.keys { all.push(#{ id: "shoot", x: 0.3, y: h - 0.17, w: 0.4, h: 0.14, label: "Shoot" }); }
        }
        if this.may_go_on() { all.push(#{ id: "leave", x: 0.27, y: 0.17, w: 0.46, h: 0.09, label: "Go on to the next hole, with one star" }); }
    }
    if this.phase == "roll" && !this.tricked { all.push(#{ id: "trick", x: 0.25, y: h - 0.2, w: 0.5, h: 0.16, label: this.trick_name() }); }
    all
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    switch id {
        "one" | "two" => { let p = if id == "one" { 1 } else { 2 }; if p != this.players { this.sums = [0, 0]; } this.players = p; sound("tap"); }
        "view" => { this.high = !this.high; sound("tap"); }
        "help" => { if this.phase == "aim" { this.high = false; this.begin_think(); } }
        "shoot" => this.shoot(),
        "trick" => { return this.do_trick(); }
        "leave" => { sound("tap"); this.finish_hole(); }
        "left" | "right" => {}
        _ => { return this.trek_spot(id); }
    }
    "keep"
}
fn begin(n) {
    this.set_hole(n);
    if n > trek_last() { this.tell("wild"); } else if n == trek_first(this.now.land) && n > 1 { this.tell("land" + this.now.land); }
    if n == 1 { this.tell("first"); }
}

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() { return false; }
    if this.phase == "fly" { this.came = 99.0; return true; }
    if this.phase == "roll" { return this.do_trick(); }
    if this.phase != "aim" { return false; }
    if this.high { this.high = false; return true; }
    // Where it began, how far it's pulled, the way the view looks, and how far to the side of that the shot goes
    this.sling = [x, y, this.cam, 0.0, 0.0, x, y];
    this.yaw = this.cam;
    true
}
fn on_move(x, y) {
    if this.sling == () { return false; }
    let p = this.sling;
    let dx = x - p[0]; let dy = y - p[1];
    let far = distance(0, 0, dx, dy);
    p[5] = x; p[6] = y;
    if far > 0.03 {
        // A full pull is shorter where there's less room, so there's always enough
        let edge = 2.0;
        if dx > 0.001 { edge = min(edge, (0.97 - p[0]) / (dx / far)); } if dx < -0.001 { edge = min(edge, (p[0] - 0.03) / (-dx / far)); }
        if dy > 0.001 { edge = min(edge, (view_height() - 0.03 - p[1]) / (dy / far)); } if dy < -0.001 { edge = min(edge, (p[1] - 0.03) / (-dy / far)); }
        let full = limit(edge, 0.13, 0.36);
        this.power = limit((far - 0.03) / (full - 0.03), 0.03, 1.0);
        p[3] = atan(-dx, dy); p[4] = far;
        this.keys = false; this.helped = false;
    } else { p[4] = 0.0; }
    this.sling = p;
    if p[4] > 0.0 { this.yaw = p[2] + p[3]; }
    true
}
fn on_release(x, y) {
    if this.sling == () { return false; }
    this.on_move(x, y);
    let far = this.sling[4];
    this.sling = ();
    if far > 0.0 { this.shoot(); }
    true
}

fn on_key(full) {
    // (The second controller is for whoever's turn it is, too)
    let key = if full.starts_with("2:") { full.sub_string(2) } else { full };
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.on_map() && key == "p" { return this.on_spot(if this.players == 1 { "two" } else { "one" }); }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if key == "m" { return this.on_spot("map"); }
    if this.phase == "fly" { if act { this.came = 99.0; return true; } return false; }
    if this.phase == "roll" { if act || key == "e" { return this.do_trick(); } return false; }
    if this.phase != "aim" { return false; }
    if key == "v" { return this.on_spot("view"); }
    if key == "h" { return this.on_spot("help"); }
    if this.high && act { this.high = false; return true; }
    if act { if !this.keys { this.keys = true; return true; } this.shoot(); return true; }
    if is_steering(key) { this.high = false; return true; }
    false
}

/* ---- What's said ---- */

fn status() {
    if this.trek.screen == "map" { return if this.players == 2 { "Two players, taking turns" } else { "" }; }
    let who = if this.players == 2 { ["Blue", "Orange"][this.turn] + "'s turn. " } else { "" };
    this.trek_name() + ", " + this.now.name + ". " + who + "Strokes: " + this.me().strokes
}
fn finished() { false }
fn share() {
    if this.players == 2 && this.sums[0] + this.sums[1] > 0 { return "Goo Golf for two: " + this.sums[0] + " to " + counted(this.sums[1], "stroke") + "."; }
    if this.trek.level <= this.best.len() && this.best[this.trek.level - 1] > 0 { "I did " + this.now.name + " in " + this.best[this.trek.level - 1] + if this.best[this.trek.level - 1] == 1 { " stroke!" } else { " strokes!" } } else { counted(this.trek_total(), "star") + " in Goo Golf!" }
}

/* ---- Drawing ---- */

fn draw() {
    this.lay_out();
    if this.on_map() { this.draw_map(); this.draw_talk(); return; }
    let look = content("lands")[this.now.land];
    this.look_at_it();
    sky(look.sky[0], look.sky[1]);
    if this.high { haze(look.sky[1], 120, 260); } else { haze(look.sky[1], 26, 62); }
    sunlight(look.sun[0], look.sun[1], look.sun[2], look.sun[3]);
    this.draw_course(look);
    this.draw_crowd(look);
    this.draw_goos();
    this.draw_aim(look);
    this.draw_words();
    this.draw_talk();
}

fn draw_course(look) {
    let now = this.now;
    let n = this.trek.level;
    solid_land("hole");
    solid_block(#{ x: now.wide / 2.0, y: -3.0, z: now.deep / 2.0, w: 320, h: 6, d: 320, color: look.sea, look: "water", flow: this.time * 0.5 });
    if model("still", n) { this.draw_still(look, n); end_model(); }
    solid_model("still", #{ x: 0, y: 0, z: 0 });
    this.draw_posts(look);
    // The cup, with its flag, which goes up for a ball that's near
    let cup = now.cup;
    let b = if this.phase == "roll" || this.phase == "sink" { this.rolling[0] } else { this.me().ball };
    let near = limit((3.4 - distance(b.x, b.z, cup[0], cup[1])) / 1.6, 0.0, 1.0);
    if this.high { near = 0.0; }
    let up = cup[3] + near * 2.0;
    // (Down to the bottom of the cup)
    let deep = pit_deep();
    solid_can(#{ x: cup[0], y: up + 1.25 - deep / 2.0, z: cup[1], w: 0.09, h: 2.5 + deep, round: 0.03, color: "#f7f7ff" });
    for i in 0..8 {
        // Eight tapered pieces, each as high where it begins as the one before it ends, so its edges are straight
        let k = i / 2.0; let high = 0.66 * (1.0 - i / 8.4);
        solid_can(#{ x: cup[0] + 0.12 + i * 0.128, y: up + 2.15 + wave(3.0, k * 0.9) * 0.03 * k, z: cup[1] + wave(3.0, k * 0.9 + 1.0) * 0.04 * k, w: high, h: 0.136, d: 0.06, top: (1.0 - (i + 1) / 8.4) / (1.0 - i / 8.4), roll: 90, color: look.flag });
    }
    let time = this.time;
    for m in course_now("hole", time) {
        let i = m.thing;
        for k in now.moves { if k.thing != i { continue; } this.draw_moving(k, m, look); }
    }
}

// They're up when a goo falls in, stir as one comes near, and sigh for one that has to go back
fn draw_crowd(look) {
    let stands = this.now.stands ?? []; if stands.is_empty() { return; }
    let cup = this.now.cup; let glad = 0.0;
    if this.phase == "sink" || this.phase == "done" { glad = 1.0; }
    else if this.phase == "roll" { for b in this.rolling { if distance(b.x, b.z, cup[0], cup[1]) < 2.2 { glad = 0.4; } } }
    for i in 0..stands.len() {
        let s = stands[i];
        solid_can(#{ x: s[0], y: -0.5, z: s[1], w: 4.5, h: 1.4, top: 0.92, color: look.cliff, look: "stone" }); solid_can(#{ x: s[0], y: 0.24, z: s[1], w: 4.7, h: 0.32, round: 0.14, color: look.rough, look: look.rough_look });
        draw_stand(#{ x: s[0], y: 0.4, z: s[1], turn: s[2], seats: 4, rows: 1, size: 0.88, full: 1.0, color: look.rail[0], glad: glad, sad: this.phase == "back", key: this.trek.level * 2 + i });
    }
}

fn draw_moving(k, m, look) {
    m.w = k.w; m.h = k.h; m.d = k.d;
    if k.round != () { m.round = k.round; }
    switch k.show {
        "sail" => {
            m.color = "#fff6ea"; solid_block(m);
            m.w = 0.1; m.d = 0.2; m.color = look.rail[0]; solid_block(m);
        }
        "bar" => { m.color = look.rail[1]; solid_block(m); m.w *= 0.24; m.h += 0.03; m.d += 0.03; m.color = "#ffffff"; solid_block(m); }
        "hammer" => {
            m.color = look.hammer; solid_block(m);
            m.h *= 0.3; m.w += 0.06; m.d += 0.06; m.color = "#ffffff"; solid_block(m);
            // Its rod, from its middle up to where it hangs
            let r = m.roll * 0.0174533; let t = m.turn * 0.0174533;
            let ux = sin(r) * cos(t); let uy = cos(r); let uz = -sin(r) * sin(t);
            solid_can(#{ x: m.x + ux * 2.2, y: m.y + uy * 2.2, z: m.z + uz * 2.2, w: 0.14, h: 3.7, roll: m.roll, turn: m.turn, color: "#e6e9f5" });
        }
        "slider" => { m.color = look.rail[1]; solid_block(m); solid_goo(#{ name: "face" + k.thing, x: m.x + sin(m.turn * 0.0174533) * 0.31, y: m.y - 0.3, z: m.z + cos(m.turn * 0.0174533) * 0.31, size: 0.62, body: false, loose: 0, turn: m.turn, color: look.rail[1], mood: "sleepy" }); }
        _ => {
            m.color = look.raft; solid_block(m);
            m.h = 0.06; m.y += 0.17; m.w -= 0.5; m.d -= 0.5; m.color = "#ffffff"; solid_block(m); m.w -= 0.14; m.d -= 0.14; m.y += 0.012; m.color = look.raft; solid_block(m);
        }
    }
}

// Posts, see-through while one stands between the camera and whose turn it is
fn draw_posts(look) {
    let sx = -sin(this.cam); let sz = cos(this.cam);
    for s in this.still.solids {
        if s.show != "post" { continue; }
        let dx = s.x - this.look[0]; let dz = s.z - this.look[2];
        let near = dx * sx + dz * sz; let aside = abs(dx * sz - dz * sx);
        let clear = if this.high || this.phase == "fly" { 1.0 } else { limit(max((aside - s.w * 0.56 - 0.2) / 0.5, max((0.2 - near) / 0.5, (near - 3.8) / 0.6)), 0.26, 1.0) };
        s.color = look.post; s.look = "stone"; s.round = 0.12; let top = look.rail[0];
        if clear < 0.98 { s.color = fade(look.post, clear); s.look = "plain"; top = fade(top, clear); }
        solid_can(s); solid_ball(#{ x: s.x, y: s.y + 1.2, z: s.z, size: s.w * 1.12, color: top });
    }
}

fn draw_still(look, n) {
    let k = 0;
    for s in this.still.solids {
        if s.slide != () || s.spin != () || s.whirl != () || s.swing != () { continue; }
        k += 1;
        switch s.show {
            "rail" => { s.color = look.rail[k % 2]; s.look = "plain"; solid_block(s); }
            "bridge" => {
                // (Drawn a little over the ground it lies on at both ends, or the two would show through each other)
                s.y += 0.045; s.d += 0.3;
                s.color = look.raft; solid_block(s);
                // Pale edges, so its sides are easy to see
                let t = s.turn * 0.0174533;
                for side in [-1, 1] { solid_block(#{ x: s.x + cos(t) * side * (s.w / 2.0 - 0.09), y: s.y + 0.02, z: s.z - sin(t) * side * (s.w / 2.0 - 0.09), w: 0.16, h: 0.31, d: s.d, turn: s.turn, tilt: s.tilt, round: 0.05, color: "#ffffff" }); }
            }
            "roof" => { s.color = fade(look.glass, 0.42); solid_block(s); }
            "post" => {} // (Drawn each time, since it may need to be seen through)
            "hub" => { s.color = "#ffffff"; s.round = 0.15; solid_can(s); solid_ball(#{ x: s.x, y: s.y + 0.6, z: s.z, size: 0.5, color: look.rail[0] }); }
            "bumper" => { s.color = "#ff6fae"; s.round = 0.3; s.look = "jelly"; solid_can(s); solid_can(#{ x: s.x, y: s.y + 0.1, z: s.z, w: s.w + 0.14, h: 0.24, round: 0.12, color: "#ffffff" }); }
            "block" => { s.color = look.post; s.look = "stone"; solid_block(s); }
            "sticky" => {
                s.color = "#c04fe0"; s.look = "jelly"; solid_block(s);
                // Drips down its front and back
                let t = s.turn * 0.0174533;
                for i in 0..max((s.w / 0.7).to_int(), 1) { for f in [-1, 1] { let off = (i + 0.5) * 0.7 - s.w / 2.0; let long = 0.4 + luck(i * 7 + k) * s.h * 0.45;
                    solid_ball(#{ x: s.x + cos(t) * off + sin(t) * f * s.d / 2.0, y: s.y + s.h / 2.0 - long / 2.0 - 0.06, z: s.z - sin(t) * off + cos(t) * f * s.d / 2.0, w: 0.34, h: long, d: 0.3, color: "#dc7ff5", look: "jelly" }); } }
            }
            "mill" => { s.color = look.mill; solid_block(s); }
            "gate" => {
                s.color = look.rail[1]; solid_block(s);
                let t = s.turn * 0.0174533;
                for i in 0..(s.w / 0.8).to_int() { let off = (i + 0.5) * 0.8 - s.w / 2.0 + 0.1; for f in [-1, 1] { solid_block(#{ x: s.x + cos(t) * off + sin(t) * f * 0.25, y: s.y, z: s.z - sin(t) * off + cos(t) * f * 0.25, w: 0.3, h: 1.1, d: 0.06, turn: s.turn, roll: 24.0, round: 0.02, color: "#ffffff" }); } }
            }
            _ => {}
        }
    }
    for e in this.still.extra {
        let t = e.turn * 0.0174533;
        switch e.what {
            "arrow" => for s in [-1, 1] { solid_block(#{ x: e.x + cos(t) * s * 0.34, y: land_high("hole", e.x, e.z) + 0.02, z: e.z - sin(t) * s * 0.34, w: 0.94, h: 0.04, d: 0.24, turn: e.turn + s * -38.0, round: 0.02, color: "#ffffff" }); },
            "roof" => {
                // Pitched, and no deeper than the wall under it, so the sails turn in front of it
                let half = e.w / 2.0; let high = 1.75; let long = distance(0, 0, half, high);
                for s in [-1, 1] { let off = s * half / 2.0; solid_block(#{ x: e.x + cos(t) * off, y: e.y + high / 2.0, z: e.z - sin(t) * off, w: long + 0.16, h: 0.26, d: 1.94, turn: e.turn, roll: s * atan(high, half) * 57.29578, round: 0.08, color: look.rail[0] }); }
                for i in 0..16 { let k = (i + 0.5) / 16.0; solid_block(#{ x: e.x, y: e.y + high * k, z: e.z, w: e.w * (1.0 - k), h: high / 16.0 + 0.005, d: 1.7, turn: e.turn, round: 0.0, color: look.mill }); }
                solid_can(#{ x: e.x + sin(t) * 1.14, y: e.y - 0.4, z: e.z + cos(t) * 1.14, w: 0.5, h: 0.5, tilt: 90, turn: e.turn, round: 0.14, color: look.rail[1] });
            }
            "frame" => {
                for s in [-1, 1] { let off = s * (e.w / 2.0 + 0.45); solid_can(#{ x: e.x + cos(t) * off, y: e.y + 2.1, z: e.z - sin(t) * off, w: 0.34, h: 5.2, round: 0.08, color: look.post, look: "stone" }); }
                solid_block(#{ x: e.x, y: e.y + 4.65, z: e.z, w: e.w + 1.5, h: 0.36, d: 0.4, turn: e.turn, round: 0.12, color: look.rail[0] });
            }
            "fan" => {
                solid_can(#{ x: e.x, y: e.y + 0.4, z: e.z, w: 0.5, h: 1.2, round: 0.1, color: look.post, look: "stone" });
                solid_can(#{ x: e.x, y: e.y + 1.4, z: e.z, w: 1.5, h: 0.5, tilt: 90, turn: e.turn, round: 0.2, color: look.rail[1] });
                for i in 0..3 { solid_block(#{ x: e.x + sin(t) * 0.27, y: e.y + 1.4, z: e.z + cos(t) * 0.27, w: 0.26, h: 1.2, d: 0.06, roll: i * 60.0, turn: e.turn, round: 0.02, color: "#ffffff" }); }
            }
        }
    }
    let cup = this.now.cup;
    draw_pit(cup[0], cup[3], cup[1], "#ffffff", "#cfd4ea", "#150e28");
    for p in this.now.pipes {
        draw_pit(p[0], p[1], p[2], look.rail[1], mix(look.rail[1], "#241a40", 0.45), "#150e28");
        // Where it comes out: a bent pipe that looks the way it goes
        let sx = sin(p[6]); let sz = -cos(p[6]);
        solid_ball(#{ x: p[3] - sx * 0.6, y: p[4] + 0.7, z: p[5] - sz * 0.6, size: 1.35, color: look.rail[1] });
        solid_can(#{ x: p[3] - sx * 0.1, y: p[4] + 0.75, z: p[5] - sz * 0.1, w: 1.3, h: 0.7, tilt: 90, turn: -p[6] * 57.29578, round: 0.1, color: look.rail[1] });
        solid_can(#{ x: p[3] + sx * 0.24, y: p[4] + 0.75, z: p[5] + sz * 0.24, w: 0.96, h: 0.06, tilt: 90, turn: -p[6] * 57.29578, color: "#241a40" });
    }
    for t in this.still.trees { let y = land_high("hole", t[0], t[1]); stand(this.now.land, t[0], y - 0.05, t[1], t[2], t[3] * 5 + n, look); }
}

// How deep the cup and the pipes go: a goo that's in is out of sight
fn pit_deep() { 2.4 }

// A hole in the ground, open from above: a lip around it, a lining of staves that get darker on the way down, and its floor
fn draw_pit(x, y, z, lip, inside, floor) {
    let deep = pit_deep(); let part = deep / 4.0;
    for k in 0..24 {
        let a = k * 15.0; let q = a.to_radians();
        for i in 0..4 { solid_block(#{ x: x + sin(q) * 0.66, y: y - (i + 0.5) * part, z: z + cos(q) * 0.66, w: 0.2, h: part, d: 0.06, round: 0.0, turn: a, color: mix(inside, floor, i / 3.2) }); }
        solid_block(#{ x: x + sin(q) * 0.68, y: y + 0.0, z: z + cos(q) * 0.68, w: 0.215, h: 0.08, d: 0.13, round: 0.015, turn: a, color: lip });
    }
    solid_can(#{ x: x, y: y - deep - 0.02, z: z, w: 1.32, h: 0.04, color: floor });
}

// A tree or whatever grows in a land
fn stand(land, x, y, z, size, k, look) {
    let l = luck(k);
    switch land {
        0 => if k % 4 == 0 { grow_toadstool(x, y, z, 0.9 * size, "#ff5f6d"); } else { solid_tree(#{ x: x, y: y, z: z, w: 1.9 * size, h: (2.2 + l) * size, color: [look.leaf, "#8fcf4a", "#d8c840"][k % 3], trunk: "#8a5a3c", seed: k }); },
        1 => if k % 3 == 0 { for i in 0..3 { solid_can(#{ x: x, y: y + 0.3 + i * 0.55 * size, z: z, w: (0.8 - i * 0.02) * size, h: 0.56 * size, round: 0.05, turn: i * 25.0, color: look.post, look: "stone" }); } } else { grow_cactus(x, y, z, size, (1.2 + l) * size, look.leaf, k); },
        2 => if k % 4 == 0 { grow_crystals(x, y, z, 1.5, "#a8dcff", "jelly"); } else { solid_tree(#{ x: x, y: y, z: z, w: 1.6 * size, h: (2.4 + l) * size, color: look.leaf, trunk: "#7a5a4c", seed: k, kind: "pine" }); solid_ball(#{ x: x + 0.5, y: y, z: z + 0.4, w: 0.9, h: 0.4, d: 0.8, color: "#ffffff" }); },
        _ => if k % 2 == 0 { grow_crystals(x, y, z, 1.8, ["#c05ae8", "#5fd0ff", "#ff6fb0"][k % 3], "glow"); } else { grow_glowcap(x, y, z, 1.5 * size, (1.6 + l * 0.7) * size, (l - 0.5) * 0.7, "#6a4f8f", look.leaf, "jelly"); }
    }
}

// A waiting player's coin: all of their color, with their eyes, so it's clear whose it is
fn draw_coin_of(p, b, size) {
    let name = "coin of " + p; let color = ["hero", "second"][p];
    if model(name) {
        solid_can(#{ y: 0.0, w: 0.9, h: 0.14, round: 0.06, color: color });
        for x in if p == 0 { [-0.16, 0.16] } else { [0.0] } {
            let w = if p == 0 { 0.22 } else { 0.34 };
            solid_can(#{ x: x, y: 0.03, w: w, h: 0.12, round: 0.02, color: "#ffffff" });
            solid_can(#{ x: x, y: 0.045, w: w * 0.5, h: 0.12, round: 0.02, color: "#1b1236" });
        }
        end_model();
    }
    let face = -this.cam * 57.29578;
    // (Stuck to a wall, it lies against that)
    if b.held != () && b.ny < 0.6 { let half = b.size / 2.0; solid_model(name, #{ x: b.x - b.nx * half, y: b.y, z: b.z - b.nz * half, size: size, turn: atan(b.nx, b.nz) * 57.29578, tilt: 90 }); return; }
    solid_model(name, #{ x: b.x, y: b.y - b.size / 2.0 + 0.02, z: b.z, size: size, turn: face });
}

fn draw_goos() {
    for p in 0..this.goos.len() {
        let mine = p == this.turn;
        let list = if mine && (this.phase == "roll" || this.phase == "sink") { this.rolling } else { [this.goos[p].ball] };
        if this.goos[p].done && !(mine && this.phase == "sink") { continue; }
        for i in 0..list.len() {
            let b = list[i];
            let size = b.size;
            let color = ["hero", "second"][p];
            if b.wet { continue; }
            let w = size * 1.12; let h = size * 1.12; let y = b.y - size / 2.0;
            let map = #{ name: "goo" + p + i, x: b.x, z: b.z, color: color, foot: 0.0, eyes: if p == 0 { "round" } else { "one" }, loose: 0.7 };
            if mine && this.phase == "roll" && this.trick_time > 0.0 && this.now.trick == "flat" { w = 0.95; h = 0.3; }
            if b.held != () { map.mood = "joy"; map.foot = 0.55; }
            map.turn = -this.cam * 57.29578;
            if mine && this.phase == "roll" && b.held == () {
                let v = distance(0, 0, b.vx, b.vz);
                // It tumbles the way it goes
                if v > 0.6 { map.turn = -atan(b.vx, -b.vz) * 57.29578; map.tilt = -(this.went % 360.0); map.loose = 0.25; }
                map.mood = if v > 9.0 { "surprised" } else { "happy" };
            }
            if mine && this.phase == "sink" { map.mood = "joy"; }
            if mine && this.sling != () && this.sling[4] > 0.0 {
                // Stretched back like a sling
                let s = this.power;
                map.mood = "worried"; w *= 1.0 - s * 0.1;
                let bx = -sin(this.yaw); let bz = cos(this.yaw);
                for k in 0..5 { let t = (k + 1) / 5.0; let r = size * (0.92 - t * 0.5); solid_ball(#{ x: b.x + bx * t * s * 1.9, y: b.y - size * 0.1, z: b.z + bz * t * s * 1.9, size: r, color: color, look: "jelly" }); }
            }
            let coin = this.coin_of(p);
            if coin > 0.0 {
                // It melts down to a coin, or springs up out of one
                this.draw_coin_of(p, b, 0.86 * coin);
                if coin > 0.85 { continue; }
                w *= 1.0 + coin * 0.35; h *= 1.0 - coin * 0.95 + sin(coin * 3.1416) * 0.12; map.y = y; map.mood = "joy";
                map.w = w; map.h = h; solid_goo(map); continue;
            }
            map.w = w; map.h = h; map.y = y - (h - size) * 0.3;
            solid_goo(map);
        }
    }
}

// The way it will go, as dots that shrink
fn draw_aim(look) {
    if this.phase != "aim" || this.high || this.talking() { return; }
    let pulling = this.sling != () && this.sling[4] > 0.0;
    if !pulling && !this.keys { return; }
    let b = this.me().ball;
    let way = roll_ahead(this.sent(b, this.yaw, this.power), "hole", this.time, if this.helped { max(this.tap + 0.1, 1.4) } else { 0.55 + this.power * 0.85 }, 0.05);
    let n = way.points.len();
    let last = [b.x, b.z];
    for i in 1..n {
        let p = way.points[i];
        if distance(last[0], last[1], p[0], p[2]) < 0.42 { continue; }
        last = [p[0], p[2]];
        let r = 0.32 * (1.0 - 0.55 * i / n);
        if this.helped && this.tap > 0.0 && i * 0.05 >= this.tap { solid_star(#{ x: p[0], y: p[1] + 0.35, z: p[2], w: 0.8, h: 0.8, d: 0.25, turn: -this.cam * 57.29578, color: "gold", look: "glow" }); break; }
        solid_ball(#{ x: p[0], y: p[1], z: p[2], size: r, color: mix("#ffffff", "gold", this.power), look: "glow" });
    }
    if pulling {
        // Under the finger: where it began, and how far it's pulled
        let p = this.sling;
        plain_oval(p[0] - 0.02, p[1] - 0.02, 0.04, 0.04, fade("light", 0.75));
        line(p[0], p[1], p[5], p[6], 0.012, fade("light", 0.5));
        ring(p[5] - 0.055, p[6] - 0.055, 0.11, 0.11, 0.012, mix("light", "gold", this.power));
    }
}


fn draw_words() {
    let h = view_height();
    if this.trek.screen == "end" { this.draw_end(); return; }
    if this.phase == "fly" { badge(this.trek_name(), 0.33, 0.06, 0.34); lines_in_pill(this.now.name, 0.21); hint("Three stars: in " + this.now.par, 0.31); return; }
    if this.talking() { return; }
    let n = this.me().strokes;
    let left = max(this.now.par - n, 0);
    badge(if this.players == 2 { ["Blue", "Orange"][this.turn] } else { this.trek_name() }, 0.165, 0.03, 0.295);
    if this.players == 2 { plain_oval(0.178, 0.055, 0.035, 0.035, ["hero", "second"][this.turn]); }
    // How many strokes, and how many the next star allows
    let next = if n < this.now.par || (n == this.now.par && this.phase != "aim") { 3 } else if n < this.now.par + 2 || (n == this.now.par + 2 && this.phase != "aim") { 2 } else { 1 };
    badge("Strokes " + n, 0.47, 0.03, 0.27);
    star_badge(next, 0.76, 0.03, 0.21);
    for s in this.spots() {
        switch s.id {
            "map" => draw_map_button(s),
            "view" => { rect(s.x, s.y, s.w, s.h, s.w * 0.36, if this.high { paint("button") } else { paint("shade") }); ring(s.x + 0.025, s.y + 0.025, 0.055, 0.055, 0.011, "light"); line(s.x + 0.074, s.y + 0.074, s.x + 0.094, s.y + 0.094, 0.014, "light"); }
            "help" => { rect(s.x, s.y, s.w, s.h, s.w * 0.36, paint("shade")); goo(#{ name: "dimple help", x: s.x + 0.018, y: s.y + 0.018, size: 0.084, color: "dimple", mood: if this.phase == "think" { "surprised" } else { "happy" } }); }
            "left" => round_turn(s, false),
            "right" => round_turn(s, true),
            "shoot" => draw_button(s, "Shoot", paint("good"), true),
            "trick" => { rect(s.x, s.y, s.w, s.h, 0.07, paint("button")); sign(this.trick_sign(), s.x + 0.03, s.y + 0.03, 0.1, 0.1, paint("star"), if this.now.trick == "hop" { -90 } else { 0 }); text(this.trick_name(), s.x + 0.31, s.y + s.h / 2.0, fits(this.trick_name(), 0.32, 0.07), "light"); }
            "leave" => draw_button(s, "Go on, 1 star", paint("off"), true),
            _ => {}
        }
    }
    if this.phase == "think" { hint("Dimple is working it out", h - 0.3); }
    if this.phase == "aim" && !this.high {
        let pulling = this.sling != () && this.sling[4] > 0.0;
        if pulling || this.keys {
            bar(this.power, 0.27, h - (if this.keys && !pulling { 0.225 } else { 0.1 }), 0.46, 0.045, mix("#ffb52e", "bad", this.power));
        } else if n == 0 && this.trek.level < 3 { hint("Pull back anywhere, then let go", h - 0.25); }
        else if n == 0 { hint(this.trick_name() + ": tap as it rolls", h - 0.25); }
        if this.helped { hint(if this.tap > 0.0 { "Then tap at the star" } else { "Dimple would do this" }, h - 0.3); }
    }
    if this.high { hint("Tap to go back to the ball", h - 0.1); }
    if this.phase == "roll" && !this.tricked && this.trek.level == 1 && this.rolled > 0.5 { hint("Tap anywhere to hold on", h - 0.27); }
}
fn round_turn(s, right) {
    rect(s.x, s.y, s.w, s.h, 0.05, if pressing(s.id) { paint("button") } else { paint("shade") });
    sign("arrow", s.x + s.w / 2.0 - 0.042, s.y + s.h / 2.0 - 0.042, 0.084, 0.084, "light", if right { 0 } else { 180 });
}

fn draw_end() {
    let n = this.goos[0].strokes;
    if this.players == 2 {
        let m = this.goos[1].strokes;
        this.draw_trek_end(#{ title: if n == m { "A tie!" } else if n < m { "Blue wins it!" } else { "Orange wins it!" }, good: true, stars: this.won, goo: if m < n { "second" } else { "hero" }, says: "Blue " + n + ", Orange " + m + ". So far, " + this.sums[0] + " to " + this.sums[1] + "." });
    } else {
        let title = if !this.goos[0].done { "On we go!" } else if n == 1 { "Hole in one!" } else if this.won == 3 { "Wonderful!" } else if this.won == 2 { "Well played!" } else { "In it goes!" };
        let says = if !this.goos[0].done { "This hole is here whenever you like." } else if this.won < 3 { "In " + n + ". " + (if this.won == 2 { "Three" } else { "Two" }) + " stars take " + (this.now.par + if this.won == 2 { 0 } else { 2 }) + "." } else { "In " + n + if n == 1 { " stroke." } else { " strokes." } };
        this.draw_trek_end(#{ title: title, good: true, stars: this.won, goo: "hero", says: says });
    }
}

// The map: a little island of each land behind the stops
fn draw_map() {
    let look = content("lands")[this.trek.page];
    let h = view_height();
    camera(0, 9, 11, 0, 0, 0, 45);
    sky(look.sky[0], look.sky[1]);
    haze(look.sky[1], 22, 50);
    sunlight(look.sun[0], look.sun[1], look.sun[2], max(look.sun[3], 0.7));
    solid_block(#{ x: 0, y: -3.3, z: 0, w: 200, h: 6, d: 200, color: look.sea, look: "water", flow: this.time * 0.5 });
    if new_land("map" + this.trek.page, 1) { land("map" + this.trek.page, 1, #{ wide: 24, deep: 24, step: 0.25, base: -1.5, seed: this.trek.page * 5 + 2, ragged: 0.4, shore: #{ kind: "sand", over: "rough", to: 0.1 }, kinds: [#{ name: "rough", color: look.rough, cliff: look.cliff, look: look.rough_look }, #{ name: "sand", color: look.sand, cliff: look.cliff, look: "sand" }],
        parts: [#{ x: 12, z: 11.5, w: 13, d: 19, h: 0.5, soft: 0.3 }, #{ x: 9, z: 6, w: 6, d: 5, h: 1.6, soft: 0.8 }, #{ x: 15.5, z: 13, w: 5, d: 5, h: 1.2, soft: 0.8 }] }); }
    // (A land's corner is at 0, 0, so the scene stands around its middle)
    camera(12, 14.5, 25.5, 12, 0, 12.6, 43);
    solid_land("map" + this.trek.page);
    solid_block(#{ x: 12, y: -3.1, z: 12, w: 200, h: 6, d: 200, color: look.sea, look: "water", flow: this.time * 0.5 });
    if model("map" + this.trek.page) {
        for i in 0..26 { let a = i * 2.4; let r = 3.6 + luck(i * 3 + this.trek.page) * 3.4; let x = 12.0 + sin(a) * r * 0.86; let z = 11.5 + cos(a) * r * 1.2; if abs(x - 12.0) > 2.9 && land_high("map" + this.trek.page, x, z) > 0.25 { stand(this.trek.page, x, land_high("map" + this.trek.page, x, z) - 0.05, z, 0.55 + luck(i) * 0.3, i * 5 + 1, look); } }
        end_model();
    }
    solid_model("map" + this.trek.page, #{ x: 0, y: 0, z: 0 });
    this.draw_trek();
    for s in this.spots() {
        switch s.id {
            "one" | "two" => {
                let on = (s.id == "one") == (this.players == 1);
                rect(s.x, s.y, s.w, s.h, 0.045, if on { paint("panel") } else { paint("shade") });
                let k = if s.id == "one" { 1 } else { 2 };
                for i in 0..k { goo(#{ name: "who" + s.id + i, x: s.x + 0.02 + i * 0.075, y: s.y + 0.017, size: 0.078, color: ["hero", "second"][i], eyes: ["round", "one"][i], mood: if on { "happy" } else { "sleepy" } }); }
                text(if k == 1 { "1 player" } else { "2 players" }, s.x + s.w / 2.0 + 0.035 * k + 0.015, s.y + s.h / 2.0, 0.046, if on { paint("ink") } else { "light" });
                if on { sign("check", s.x + s.w - 0.055, s.y - 0.012, 0.05, 0.05, paint("good")); }
            }
            _ => {}
        }
    }
}
