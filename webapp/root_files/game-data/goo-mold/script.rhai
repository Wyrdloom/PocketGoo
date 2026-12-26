// Goo Mold: hold to pour, let go at the line. A mold is a loop of points, and vessel_fills says in which order its level strips
// fill. Everything is counted in parts of the whole mold: `level` is how much has landed, `bands` where each finished color ends,
// and a job is [who pours, up to where]. A level in `content` is [name, mold, the walls inside, jobs].
// `phase`: ready, pour, rest (it can still be topped up), grow (Puff), judge, tip (far too much, so it's tipped out), open
// (the mold opens), and won. The stars are kept as soon as the last color is in.

fn theme() { #{ button: "#c2347c", panel: "#fffdff", path: "#ffd9ee", closed: "#8d80b8", good: "good", shade: "#1a1238d8" } }
fn journey() {
    let names = []; for l in content("levels") { names.push(l[0]); }
    #{ pages: ["The Jelly Kitchen", "The Garden Party", "The Sea Shelf", "The Grand Tea"], each: 8, names: names, called: "Mold", wild: "Surprise", more: "Surprises" }
}
fn start(puzzle) {
    let game = #{ trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, time: 0.0, mold: #{}, fills: [], total: 1.0,
        phase: "ready", job: 0, level: 0.0, bands: [], misses: [], flow: 0.0, air: [], poured: 0.0, pours: 0, slips: 0, rest: 0.0, finger: false, clock: 0.0, stars: 0, wakes: 0, grown: 0.0, short: 0.0 };
    game.trek_play(1);
    game.tell("start");
    game
}

/* ---- Molds ---- */

fn begin(n) {
    let mold = if n == 0 { make_level(10, today()) } else if n > trek_last() { make_level(n - trek_last()) } else { let l = content("levels")[n - 1]; #{ name: l[0], mold: l[1], inside: l[2], jobs: l[3] } };
    this.mold = mold;
    this.fills = fills_of(mold);
    this.total = much(this.fills);
    this.job = 0; this.level = 0.0; this.bands = []; this.misses = []; this.slips = 0; this.stars = 0;
    this.fresh_job();
    if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("page" + trek_page(n)); }
    this.meet();
}
fn fresh_job() { this.phase = "ready"; this.flow = 0.0; this.air = []; this.poured = 0.0; this.pours = 0; this.rest = 0.0; this.clock = 0.0; this.finger = false; this.grown = 0.0; }
// Whoever pours for the first time says how they do it
fn meet() { if this.job < this.mold.jobs.len() && this.talk.len() == 0 { this.tell("kind" + this.mold.jobs[this.job][0]); } }
fn walls_of(mold) { content("insides")[trim_all(mold.inside)] ?? [] }
fn trim_all(s) { let t = s; t.trim(); t }
fn fills_of(mold) { let m = content("molds")[mold.mold]; vessel_fills(#{ outline: m.outline, walls: walls_of(mold), mouth: m.mouth, fine: 64 }) }
fn much(fills) { let all = 0.0; for f in fills { all += f[2] * f[3]; } all }

// A surprise: any mold with anything inside, as long as most of it can be filled
fn make(plan) {
    let mold = #{ name: content("molds")[plan.mold].name, mold: plan.mold, inside: if trim_all(plan.inside) == "none" { "" } else { trim_all(plan.inside) }, jobs: [] };
    let bare = much(fills_of(#{ mold: plan.mold, inside: "" }));
    // (Walls that shut too much of this mold off are left out for others, and for none when those do too)
    let all = ["post", "gate", "cup", "steps"];
    while mold.inside != "" && much(fills_of(mold)) < bare * 0.72 { mold.inside = if all.len() == 0 { "" } else { let i = random(all.len()); let one = all[i]; all.remove(i); one }; }
    let count = limit(plan.colors.round().to_int(), 2, 4);
    let kinds = if plan.fog { ["v", "d", "z", "p", "m"] } else { ["d", "z", "p", "m"] };
    let last = ""; let at = 0.0; let step = 0.94 / count;
    for i in 0..count {
        let kind = if i == 0 && plan.fog { "v" } else { kinds[random(kinds.len())] };
        if kind == last { kind = if kind == "z" { "d" } else { "z" }; }
        last = kind;
        at = if i == count - 1 { 0.94 } else { step * (i + 1) + (random(9) - 4) * 0.012 };
        mold.jobs.push([kind, (at * 100.0).round() / 100.0]);
    }
    mold.jobs = shuffled_jobs(mold.jobs);
    mold
}
// (Vee isn't always the first)
fn shuffled_jobs(jobs) { let by = random(jobs.len()); let all = []; for i in 0..jobs.len() { all.push([jobs[(i + by) % jobs.len()][0], jobs[i][1]]); } if all.len() > 1 { for i in 1..all.len() { if all[i][0] == all[i - 1][0] { all[i][0] = if all[i][0] == "z" { "d" } else { "z" }; } } } all }

/* ---- Pouring ---- */

// [name, color, what they say, how much a second, how long it falls, how much it grows]
fn kind_of(job) { content("kinds")[job[0]] }
fn job_now() { this.mold.jobs[min(this.job, this.mold.jobs.len() - 1)] }
fn job_from() { if this.bands.len() > 0 { this.bands[this.bands.len() - 1] } else { 0.0 } }
fn pressing() { if demo() { return this.auto != () && this.auto.pour == true; } this.finger && fingers().len() > 0 || held(" ") }
fn can_pour() { this.job < this.mold.jobs.len() && (this.phase == "ready" || this.phase == "pour" || this.phase == "rest") }

fn on_frame(seconds) {
    if demo() { this.demo_frame(seconds); }
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.finger && fingers().len() == 0 { this.finger = false; }
    this.time += seconds;
    if this.on_map() { return true; }
    if this.talk_frame(seconds) { this.finger = false; return true; }
    let kind = kind_of(this.job_now());
    let on = this.pressing() && this.can_pour();
    if on && this.phase != "pour" { this.phase = "pour"; this.pours += 1; sound("drip"); }
    if this.can_pour() {
        // The stream swells and thins, and lands a little later
        this.flow += ((if on { 1.0 } else { 0.0 }) - this.flow) * min(seconds * 11.0, 1.0);
        if !on && this.flow < 0.02 { this.flow = 0.0; }
        if this.flow > 0.0 { this.air.push([kind[4], this.flow * kind[3] * seconds]); }
    }
    let falling = [];
    for drop in this.air { let left = drop[0] - seconds; if left > 0.0 { falling.push([left, drop[1]]); } else { this.level += drop[1]; } }
    this.air = falling;
    this.level = min(this.level, 1.25);
    switch this.phase {
        "pour" => if !on { this.phase = "rest"; this.rest = 1.1; }
            else if this.level >= 1.25 { this.finger = false; this.flow = 0.0; this.phase = "rest"; this.rest = 0.0; },
        "rest" => if this.air.len() == 0 && this.flow == 0.0 {
            this.rest -= seconds;
            if this.rest <= 0.0 { if kind[5] > 1.0 { this.phase = "grow"; this.clock = 0.0; this.poured = this.level; sound("puff"); } else { this.judge(); } }
        },
        "grow" => {
            this.clock += seconds;
            let part = min(this.clock / 1.3, 1.0); part = part * part * (3.0 - 2.0 * part);
            this.level = this.poured + (this.poured - this.job_from()) * (kind[5] - 1.0) * part;
            if this.clock >= 1.3 { this.judge(); }
        }
        "judge" => { this.clock += seconds; if this.clock > 0.9 { this.next_job(); } }
        "tip" => {
            this.clock += seconds;
            if this.clock > 0.7 { this.level += (this.job_from() - this.level) * min(seconds * 6.0, 1.0); }
            if this.clock > 1.7 { this.level = this.job_from(); this.fresh_job(); }
        }
        "open" => { this.clock += seconds; if this.wakes == 0 && this.clock > 1.0 { this.wakes = 1; sound("wake"); fireworks(["star", "zip", "puff"], 0.5); } if this.clock > 3.4 { this.phase = "won"; } }
        _ => {}
    }
    true
}
// How far off the line it is, and an extra pour counts for a bit
fn judge() {
    let off = this.level - this.job_now()[1];
    this.clock = 0.0; this.short = off;
    if off > 0.11 || off < -0.11 { this.phase = "tip"; this.slips += 1; sound("off"); return; }
    this.misses.push(abs(off) + max(this.pours - 1, 0) * 0.01);
    this.bands.push(min(this.level, 1.0));
    this.phase = "judge";
    sound(if abs(off) <= 0.022 { "right" } else { "near" });
    if this.bands.len() == this.mold.jobs.len() {
        this.stars = this.stars_now();
        this.trek_won(this.stars);
    }
}
// The map is opened while the last color still lands: it counts as it would have ended up
fn settle() {
    if !["rest", "grow"].contains(this.phase) && (this.phase != "pour" || this.pressing()) || this.job < this.mold.jobs.len() - 1 { return; }
    let kind = kind_of(this.job_now()); let from = this.job_from();
    let ends = if this.phase == "grow" { this.poured } else { let sum = this.level + this.flow * kind[3] / 13.5; for d in this.air { sum += d[1]; } sum };
    this.level = from + (ends - from) * kind[5]; this.air = []; this.flow = 0.0;
    this.judge();
}
fn to_map() { this.settle(); this.finger = false; this.open_trek(); }
fn stars_now() {
    let all = 0.0; for m in this.misses { all += m; }
    all = all / this.misses.len();
    if this.slips == 0 && all <= 0.024 { 3 } else if this.slips <= 1 && all <= 0.05 { 2 } else { 1 }
}
fn next_job() {
    if this.bands.len() >= this.mold.jobs.len() { this.phase = "open"; this.clock = 0.0; this.wakes = 0; this.finger = false; sound("open"); if this.trek.level == trek_last() { this.tell("end"); } return; }
    this.job += 1; this.fresh_job(); this.meet();
}

fn on_press(x, y) {
    if this.talking() || this.on_map() { return false; }
    if this.phase == "open" { this.hurry(); return "keep"; }
    if y < 0.17 || !this.can_pour() { return false; }
    this.finger = true;
    true
}
fn on_release(x, y) { this.finger = false; "keep" }
fn hurry() { if this.clock > 1.4 { this.phase = "won"; } }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if key == "m" || (key == "Escape" && !this.on_map()) { if this.on_map() { return this.trek_play(this.trek.level); } this.to_map(); return "keep"; }
    if this.on_map() { return key == "Escape" && this.on_spot("shut") != false; }
    if key == "r" && this.phase != "won" && this.phase != "open" && this.bands.len() < this.mold.jobs.len() { return this.trek_play(this.trek.level); }
    if key == " " && this.phase == "open" { this.hurry(); return true; }
    key == " " && this.can_pour()
}
fn spot(id, x, y, w, h, label) { #{ id: id, x: x, y: y, w: w, h: h, label: label } }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "won" { return this.trek_end_spots(); }
    let all = [spot("map", 0.03, 0.03, 0.13, 0.12, "The map")];
    if this.bands.len() < this.mold.jobs.len() { all.push(spot("again", 0.84, 0.03, 0.13, 0.12, "Start this mold again")); }
    all
}
fn on_spot(id) { if this.talk_spot(id) { return "keep"; } if id == "map" && !this.on_map() { sound("tap"); this.to_map(); return "keep"; } this.trek_spot(id) }
fn finished() { false }
fn status() { "" }
fn describe() {
    if this.on_map() || this.phase == "won" { return ""; }
    let j = this.job_now(); let k = kind_of(j);
    k[0] + " pours up to " + (j[1] * 100.0).round().to_int() + " percent. It's " + (this.level * 100.0).round().to_int() + " percent full."
}

/* ---- Drawing ---- */

fn box_of() { #{ x: 0.13, y: 0.56, size: 0.74 } }
fn case_color(page) { ["#59b7e8", "#5cc98d", "#5f8df0", "#e87bb0"][page % 4] }
fn page_now() { let n = this.trek.level; if n > trek_last() { n % 4 } else if n == 0 { 3 } else { trek_page(n) } }

fn draw_room(page) {
    let c = case_color(page);
    sky(mix(c, "#3a2a6e", 0.72), mix(c, "#ffffff", 0.25));
    camera(0.0, 2.2, 9.0, 0.0, 1.75, 0.0, 40.0);
    sunlight(-0.5, 0.9, 0.7, 1.0);
    // A tiled wall, a shelf of jars, and the counter
    if model("room" + page, 1) {
        solid_block(#{ y: 2.5, z: -3.2, w: 44, h: 16, d: 0.3, color: mix(c, "#4a3a86", 0.5) });
        for r in 0..7 { for i in -8..19 { solid_block(#{ x: (i - 5) * 0.96 + (r % 2) * 0.48, y: 0.4 + r * 0.72, z: -3.02, w: 0.9, h: 0.66, d: 0.12, round: 0.08, color: mix(c, if (r * 3 + (i + 14) * 5) % 7 == 0 { "#ffffff" } else { "#6d5bb0" }, if (r * 3 + (i + 14) * 5) % 7 == 0 { 0.45 } else { 0.42 }) }); } }
        solid_block(#{ y: -0.45, z: 0.0, w: 40, h: 0.5, d: 6.4, round: 0.12, color: mix(c, "#ffffff", 0.55), look: "stone" });
        solid_block(#{ y: -2.6, z: 0.2, w: 40, h: 3.9, d: 5.8, round: 0.08, color: mix(c, "#4a3a86", 0.3) });
        solid_block(#{ y: 4.35, z: -2.6, w: 9, h: 0.14, d: 0.9, round: 0.05, color: mix(c, "#ffffff", 0.7) });
        let jars = ["dew", "zip", "puff", "mel", "vee", "hero"];
        for i in 0..6 { let x = (i - 2.5) * 0.86 + if i < 3 { -0.75 } else { 0.75 }; draw_goo_jar(x, 4.42, -2.6, jars[i], i); }
        end_model();
    }
    solid_model("room" + page, #{});
}

// A jar of goo on the shelf: goo inside glass with a shine, a label with its drop, and a lid of cloth tied with string, a
// corked flask, or a tall bottle
fn draw_goo_jar(x, y, z, color, i) {
    let pale = mix(color, "light", 0.45); let deep = mix(color, "#2a1c50", 0.25);
    switch i % 3 {
        0 => { put_can(x, y + 0.36, z, 0.64, 0.7, pale); solid_can(#{ x: x, y: y + 0.29, z: z, w: 0.67, h: 0.54, round: 0.12, color: color }); put_can(x, y + 0.73, z, 0.52, 0.08, "light"); solid_ball(#{ x: x, y: y + 0.78, z: z, w: 0.62, h: 0.24, color: deep }); for k in 0..9 { let a = k * 0.698; put_ball(x + sin(a) * 0.31, y + 0.7, z + cos(a) * 0.31, 0.14, deep); } put_can(x, y + 0.75, z, 0.575, 0.045, "#ffd34d"); }
        1 => { put_ball(x, y + 0.31, z, 0.68, color); put_can(x, y + 0.03, z, 0.44, 0.07, deep); put_can(x, y + 0.66, z, 0.26, 0.24, pale); put_can(x, y + 0.77, z, 0.34, 0.06, "light"); put_can(x, y + 0.85, z, 0.2, 0.16, "#d08a5c", 1.15); }
        _ => { solid_can(#{ x: x, y: y + 0.3, z: z, w: 0.56, h: 0.6, sides: 6, turn: 30, color: color }); solid_can(#{ x: x, y: y + 0.68, z: z, w: 0.55, h: 0.18, top: 0.5, sides: 6, turn: 30, color: pale }); put_can(x, y + 0.82, z, 0.25, 0.16, pale); put_can(x, y + 0.91, z, 0.34, 0.07, "#ffd34d"); put_ball(x, y + 0.99, z, 0.16, deep); }
    }
    // Its label, and light on the glass
    put_box(x, y + 0.28, z + 0.31, 0.34, 0.28, 0.06, "light", 0.03); put_ball(x, y + 0.25, z + 0.35, 0.13, color); solid_can(#{ x: x, y: y + 0.335, z: z + 0.35, w: 0.1, h: 0.1, top: 0, color: color }); put_egg(x - 0.2, y + 0.47, z + 0.24, 0.08, 0.2, 0.08, "light");
}

fn strip_color(at) {
    for i in 0..this.bands.len() { if at < this.bands[i] { return kind_of(this.mold.jobs[i])[1]; } }
    kind_of(this.job_now())[1]
}
// The part of the strips from one level to another, one box for each piece that's all one color
fn draw_goo(from, to, color, b) {
    let sum = 0.0; let total = this.total;
    for f in this.fills {
        let part = f[2] * f[3] / total; let low = sum; sum += part;
        if sum <= from { continue; }
        if low >= to { break; }
        let under = max(from - low, 0.0) / part; let over = min((to - low) / part, 1.0);
        plain_rect(b.x + f[0] * b.size, b.y + (f[1] + f[3] * (1.0 - over)) * b.size, f[2] * b.size, f[3] * (over - under) * b.size + 0.0012, color);
    }
}
// Where a level stands: the strip it ends in, as [x, y, wide]
fn top_of(level) {
    let sum = 0.0; let last = this.fills[this.fills.len() - 1];
    for f in this.fills { let part = f[2] * f[3] / this.total; if sum + part >= level { return [f[0], f[1] + f[3] * (1.0 - (level - sum) / part), f[2]]; } sum += part; }
    [last[0], last[1], last[2]]
}
// Every surface at that level, and how far right they go, since goo that goes under a wall stands equally high on both sides of it
fn dashes_at(level, b, color, wide) {
    let t = this.top_of(level); let all = [t]; let sum = 0.0;
    for f in this.fills { if sum >= level { break; } sum += f[2] * f[3] / this.total; if abs(f[1] - t[1]) < f[3] * 1.6 { let apart = true; for o in all { if f[0] < o[0] + o[2] && o[0] < f[0] + f[2] { apart = false; } } if apart { all.push([f[0], t[1], f[2]]); } } }
    let right = 0.0; for o in all { this.dashes(o, b, color, wide); right = max(right, o[0] + o[2]); }
    right
}
fn dashes(top, b, color, wide) {
    let y = b.y + top[1] * b.size; let x = b.x + top[0] * b.size; let long = top[2] * b.size; let n = max((long / 0.045).to_int(), 1); let step = long / n;
    for i in 0..n { plain_rect(x + i * step + step * 0.15, y - wide / 2.0, step * 0.7, wide, color); }
}
fn loop_line(points, wide) { let all = points; all.push(points[0]); stroke("line", 0, wide, all) }

fn draw_mold() {
    let b = box_of(); let m = content("molds")[this.mold.mold]; let c = case_color(this.page_now());
    let open = if this.phase == "open" { limit(this.clock / 0.7, 0.0, 1.0) } else { 0.0 };
    b.y += open * open * 1.3;
    let shiver = if this.phase == "tip" && this.clock < 0.9 { (this.clock * 50.0).sin() * 0.008 } else { 0.0 };
    b.x += shiver;
    // The block it's carved into
    rect(b.x - 0.055, b.y - 0.025, b.size + 0.11, b.size + 0.075, 0.09, mix(c, "#1c1440", 0.35));
    rect(b.x - 0.055, b.y - 0.045, b.size + 0.11, b.size + 0.075, 0.09, c);
    let line = loop_line(m.outline, 3);
    drawing(stroke("fill", 0, 3, m.outline), b.x, b.y - 0.004, b.size, [mix(c, "#1c1440", 0.6)], c);
    drawing(stroke("fill", 0, 0, m.outline), b.x, b.y, b.size, ["hollow"], c);
    if this.phase != "open" || open < 1.0 {
        let done = 0.0;
        for i in 0..this.bands.len() { this.draw_goo(done, this.bands[i], kind_of(this.mold.jobs[i])[1], b); done = this.bands[i]; }
        let filling = this.bands.len() < this.mold.jobs.len();
        let color = kind_of(this.job_now())[1];
        if filling {
            this.draw_goo(max(done, min(this.level, 1.0)), max(this.job_now()[1], done), mix(color, "#241a4c", 0.8), b);
            this.draw_goo(done, min(this.level, 1.0), color, b);
        }
        // The light on each surface
        for i in 0..this.bands.len() { let t = this.top_of(this.bands[i]); plain_rect(b.x + t[0] * b.size, b.y + t[1] * b.size, t[2] * b.size, 0.007, "#ffffff70"); }
        if filling && this.level > done + 0.002 { let t = this.top_of(min(this.level, 1.0)); plain_rect(b.x + t[0] * b.size, b.y + t[1] * b.size + wave(5.0, 0.0) * 0.0016, t[2] * b.size, 0.011, mix(color, "#ffffff", 0.55)); }
        // Bubbles on their way up
        for i in 0..7 {
            let at = fract_of(this.time * 0.16 + i * 0.37) * min(this.level, 1.0); let t = this.top_of(at); let size = 0.012 + (i % 3) * 0.006;
            if at > 0.05 && t[2] > 0.12 { ring(b.x + (t[0] + t[2] * (0.2 + (i * 0.31) % 0.6)) * b.size, b.y + t[1] * b.size, size, size, 0.003, "#ffffff80"); }
        }
        if filling && this.job_now()[0] == "v" { this.draw_fog(done, b); }
        for w in walls_of(this.mold) {
            let x1 = b.x + w[0] * b.size; let y1 = b.y + w[1] * b.size; let x2 = b.x + w[2] * b.size; let y2 = b.y + w[3] * b.size;
            // (Only where it's inside the mold)
            for part in inside_parts(w, m.outline) { let a = [x1 + (x2 - x1) * part[0], y1 + (y2 - y1) * part[0]]; let z = [x1 + (x2 - x1) * part[1], y1 + (y2 - y1) * part[1]]; line(a[0], a[1], z[0], z[1], 0.026, mix(c, "#1c1440", 0.2)); line(a[0] - 0.003, a[1] - 0.003, z[0] - 0.003, z[1] - 0.003, 0.012, mix(c, "#ffffff", 0.4)); }
        }
        drawing(line, b.x, b.y, b.size, [mix(c, "#ffffff", 0.5)], c);
        if filling && this.phase != "tip" { this.draw_marks(done, b, color); }
    }
}
fn fract_of(a) { a - a.floor() }
fn draw_fog(done, b) {
    let to = this.job_now()[1]; let part = limit((this.level - done) / (to - done) * 1.8 - 0.35, 0.0, 1.0);
    if part <= 0.0 || !["pour", "rest", "ready"].contains(this.phase) { return; }
    // It creeps down from above the line, thick as milk, with a few puffs on it
    let high = min(to + 0.12, 1.0); let low = done + (to - done) * 0.52; let from = high + (low - high) * part;
    this.draw_goo(from, high, "#cfc4f6", b);
    for i in 0..9 {
        let t = this.top_of(from + (high - from) * (0.1 + (i * 0.37) % 0.8)); let wide = min(t[2] * 0.42, 0.24) * b.size;
        plain_oval(b.x + (t[0] + (t[2] - wide / b.size) * ((i * 0.618) % 1.0)) * b.size + wave(0.6, i * 1.3) * 0.006, b.y + t[1] * b.size, wide, wide * 0.36, "#ffffff48");
    }
}
fn draw_marks(done, b, color) {
    let to = this.job_now()[1]; let grows = kind_of(this.job_now())[5]; let t = this.top_of(to);
    if grows > 1.0 && this.phase != "grow" && this.phase != "judge" { let right = this.dashes_at(done + (to - done) / grows, b, mix(color, "#ffffff", 0.35), 0.007); let h = this.top_of(done + (to - done) / grows); let y = b.y + h[1] * b.size; let x = min(b.x + right * b.size + 0.01, 0.8); rect(x, y - 0.027, 0.19, 0.054, 0.027, "#1a1238"); text("Stop here", x + 0.095, y + 0.001, 0.034, "light"); }
    this.dashes_at(to, b, "#ffffff", 0.012);
    let y = b.y + t[1] * b.size; let x = b.x + t[0] * b.size;
    plain_oval(x - 0.062, y - 0.029, 0.058, 0.058, "#ffffff"); sign("arrow", x - 0.055, y - 0.022, 0.044, 0.044, color, 0);
}
// Which parts of a wall are inside a loop, as shares of its length
fn inside_parts(w, points) {
    let cuts = [0.0, 1.0]; let dx = w[2] - w[0]; let dy = w[3] - w[1];
    for i in 0..points.len() {
        let a = points[i]; let b = points[(i + 1) % points.len()]; let ex = b[0] - a[0]; let ey = b[1] - a[1];
        let under = dx * ey - dy * ex; if abs(under) < 0.000001 { continue; }
        let t = ((a[0] - w[0]) * ey - (a[1] - w[1]) * ex) / under; let u = ((a[0] - w[0]) * dy - (a[1] - w[1]) * dx) / under;
        if t > 0.0 && t < 1.0 && u >= 0.0 && u < 1.0 { cuts.push(t); }
    }
    cuts.sort(); let all = [];
    for i in 1..cuts.len() { let mid = (cuts[i] + cuts[i - 1]) / 2.0; if is_in(w[0] + dx * mid, w[1] + dy * mid, points) { all.push([cuts[i - 1], cuts[i]]); } }
    all
}
fn is_in(x, y, points) {
    let odd = false; let b = points[points.len() - 1];
    for a in points { if (a[1] > y) != (b[1] > y) && x < a[0] + (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) { odd = !odd; } b = a; }
    odd
}

// Whoever pours hangs over the mold, looks down, and lets it run
fn draw_pourer() {
    let b = box_of(); let m = content("molds")[this.mold.mold]; let k = kind_of(this.job_now()); let x = b.x + m.mouth * b.size;
    let busy = this.flow > 0.05; let mood = if this.phase == "tip" { "worried" } else if this.phase == "judge" { "joy" } else if busy { "surprised" } else { "happy" };
        // The stream, in as many pieces as there are moments in the air, so it swells and thins as it falls
    let foot = b.y + this.top_under(m.mouth) * b.size;
    let head = 0.47;
    let n = this.air.len(); let whole = k[4]; let most = k[3];
    if n > 0 {
        let step = max(n / 26, 1); let i = 0;
        while i < n { let d = this.air[i]; let part = 1.0 - d[0] / whole; let next = 1.0 - this.air[min(i + step, n - 1)][0] / whole;
            let wide = 0.045 * limit(d[1] / (most * 0.0168), 0.12, 1.0); let y = head + (foot - head) * part * (0.35 + 0.65 * part); let up = head + (foot - head) * next * (0.35 + 0.65 * next);
            line(x, up, x, y, wide, k[1]); line(x - wide * 0.2, up, x - wide * 0.2, y, wide * 0.24, mix(k[1], "#ffffff", 0.5)); i += step; }
        if this.air[0][0] < 0.1 { plain_oval(x - 0.045, foot - 0.012, 0.09, 0.026, mix(k[1], "#ffffff", 0.45)); }
    }
    let bob = wave(1.6, 0.0) * 0.004;
    goo(#{ name: "pourer" + this.job, x: x - 0.11, y: 0.27 + bob + if busy { 0.012 } else { 0.0 }, w: 0.22 + if busy { 0.012 } else { 0.0 }, h: 0.215, color: k[1], mood: mood, look_x: 0.0, look_y: 1.0, clear: 0.35 });
}
// The surface right under the mouth
fn top_under(x) {
    let sum = 0.0; let best = 0.0;
    // (A wall in the way catches it first)
    let first = 1.0; for w in walls_of(this.mold) { let far = w[2] - w[0]; if abs(far) > 0.01 { let t = (x - w[0]) / far; if t > 0.0 && t < 1.0 { let y = w[1] + (w[3] - w[1]) * t; if y > 0.15 { first = min(first, y); } } } }
    let lowest = 0.0; for f in this.fills { if f[0] <= x && x <= f[0] + f[2] { lowest = max(lowest, f[1] + f[3]); } }
    best = lowest;
    for f in this.fills { if sum > this.level { break; } sum += f[2] * f[3] / this.total; if f[0] <= x && x <= f[0] + f[2] { best = min(best, f[1]); } }
    min(best, first)
}

/* ---- Who wakes up ---- */

// The mold's goo as a drawing: all of it in the first color, and a loop for each piece of the other colors
fn figure_lines() {
    let m = content("molds")[this.mold.mold]; let all = stroke("fill", 0, 0, m.outline);
    let sum = 0.0; let runs = [];
    for f in this.fills {
        let part = f[2] * f[3] / this.total; let mid = sum + part / 2.0; sum += part;
        let color = this.bands.len() - 1; for i in 0..this.bands.len() { if mid < this.bands[i] { color = i; break; } }
        // (On top of the one right under it, when it has its color and nearly its width)
        let found = -1;
        for i in 0..runs.len() { let r = runs[i]; let e = r.strips[r.strips.len() - 1]; if r.color == color && abs(e[1] - f[1] - f[3]) < 0.002 && min(e[0] + e[2], f[0] + f[2]) - max(e[0], f[0]) > min(e[2], f[2]) * 0.5 && abs(e[2] - f[2]) < 0.2 { found = i; break; } }
        if found >= 0 { runs[found].strips.push(f); } else { runs.push(#{ color: color, strips: [f] }); }
    }
    for r in runs {
        if r.color == 0 { continue; }
        let left = []; let right = []; let n = r.strips.len(); let step = max(n / 9, 1); let i = 0;
        while i < n { let f = r.strips[i]; let y = f[1] + if i == 0 { f[3] } else { 0.0 }; left.push([f[0] + 0.004, y]); right.push([f[0] + f[2] - 0.004, y]); if i == n - 1 { break; } i = min(i + step, n - 1); }
        if n == 1 { let f = r.strips[0]; left.push([f[0], f[1]]); right.push([f[0] + f[2], f[1]]); }
        right.reverse(); left += right;
        all += " " + stroke("fill", r.color, 0, left);
    }
    all
}
fn figure_name() { "made" + this.trek.level + "-" + this.mold.mold + this.mold.jobs.len() }
fn draw_figure(t) {
    let name = this.figure_name(); let m = content("molds")[this.mold.mold];
    if new_shape(name, 1) {
        let colors = []; for j in this.mold.jobs { colors.push(kind_of(j)[1]); }
        shape(name, 1, #{ drawing: this.figure_lines(), colors: colors, thick: 0.9, face: #{ x: m.face[0], y: m.face[1], size: m.face[2] } });
    }
    let up = limit(t * 1.7, 0.0, 1.0); let pop = 1.0 + 0.2 * (up * 9.42).sin() * (1.0 - up);
    let awake = t > 0.7; let card = this.phase == "won";
    // (With the end card open, it stands on the shelf above it)
    let to = glide("shelf", if card { 1.0 } else { 0.0 });
    if to < 0.5 {
        solid_can(#{ y: -0.12, w: 3.3, h: 0.16, top: 0.94, round: 0.07, color: "light" });
        solid_can(#{ y: -0.02, w: 2.9, h: 0.1, top: 0.96, round: 0.04, color: mix(case_color(this.page_now()), "#ffffff", 0.4) });
    }
    solid_shape(name, #{ name: "awake", y: 0.02 + 4.4 * to + abs((up * 3.14159).sin()) * 0.7, z: -2.3 * to, size: (3.2 - 1.45 * to) * (0.55 + 0.45 * up) * pop, turn: (1.0 - up) * 200.0 + wave(1.1, 0.0) * 18.0, mood: if !awake { "surprised" } else { "joy" }, clear: 0.2, wave: if awake { 0.4 } else { 0.0 }, flap: if awake { 0.5 } else { 0.0 } });
}

fn draw_play() {
    let page = this.page_now(); let jobs = this.mold.jobs;
    this.draw_room(page);
    let shown = this.phase == "open" || this.phase == "won";
    if shown && (this.phase == "won" || this.clock > 0.35) { this.draw_figure(if this.phase == "won" { 9.0 } else { this.clock - 0.35 }); }
    if this.phase == "won" { return; }
    if this.phase != "open" || this.clock < 0.8 { this.draw_mold(); }
    if this.phase == "open" { if this.clock > 1.0 { let words = "It's a " + content("molds")[this.mold.mold].name.to_lower() + "!"; if words.contains(" a octopus") { words = "It's an octopus!"; } rect(0.2, 0.2, 0.6, 0.13, 0.06, "#1a1238d0"); text(words, 0.5, 0.266, fits(words, 0.54, 0.066), "light"); } return; }
    this.draw_pourer();
    // Who comes when, up to four of them
    let n = jobs.len(); let step = 0.115; let x = 0.5 - n * step / 2.0;
    rect(x - 0.02, 0.17, n * step + 0.04, 0.092, 0.045, "#1a1238c8");
    for i in 0..n {
        let k = kind_of(jobs[i]); let cx = x + (i + 0.5) * step; let now = i == this.job && i >= this.bands.len();
        if now { frame(cx - 0.045, 0.173, 0.09, 0.086, 0.043, 0.005, "star"); }
        goo(#{ name: "job" + i, x: cx - 0.033, y: 0.182, size: 0.066, color: k[1], mood: if i < this.bands.len() { "joy" } else if now { "happy" } else { "sleepy" }, loose: 0.2 });
        if i < this.bands.len() { plain_oval(cx + 0.008, 0.212, 0.04, 0.04, "good"); sign("check", cx + 0.014, 0.218, 0.028, 0.028, "light"); }
    }
    // What just happened, or who's pouring
    let k = kind_of(this.job_now());
    if this.phase == "judge" {
        let off = abs(this.short); let words = if off <= 0.022 { "Just right!" } else if this.short > 0.0 { "A drop too much" } else { "A drop short" };
        this.say_big(words, if off <= 0.022 { "star" } else { "light" });
    } else if this.phase == "tip" { this.say_big(if this.short > 0.0 { "Too much! Out it goes" } else { "Too little! Once more" }, "light"); }
    else if this.phase == "rest" && this.air.len() == 0 { this.say_big("A bit more? Pour now", "light"); }
    else if this.phase == "grow" { this.say_big("Growing...", "light"); }
    else { this.say_big(k[0] + ": " + k[2], "light"); }
}
fn say_big(words, color) { if this.talking() { return; } rect(0.06, 1.37, 0.88, 0.1, 0.05, "#1a1238d8"); text(words, 0.5, 1.421, fits(words, 0.8, 0.05), color); }

fn draw() {
    if this.on_map() { this.draw_room(this.trek.page); if this.talking() { this.draw_talk(); } else { this.draw_trek(); } return; }
    this.draw_play();
    if this.phase != "won" {
        rect(0.03, 0.03, 0.13, 0.12, 0.045, "#1a1238d8"); sign("star", 0.062, 0.057, 0.066, 0.066, "star");
        rect(0.19, 0.03, 0.62, 0.12, 0.045, "#1a1238d8"); text(this.mold.name, 0.5, 0.075, fits(this.mold.name, 0.56, 0.058), "light"); text(this.trek_name(), 0.5, 0.123, 0.034, "#d9d2ff");
        if this.bands.len() < this.mold.jobs.len() { rect(0.84, 0.03, 0.13, 0.12, 0.045, "#1a1238d8"); text("Again", 0.905, 0.092, 0.04, "light"); }
    } else {
        this.draw_trek_end(#{ title: ["It's awake!", "Lovely jelly!", "A perfect pour!"][this.stars - 1], good: true, stars: this.stars, goo: kind_of(this.mold.jobs[0])[1], says: if this.stars == 3 { "Right on every line." } else if this.slips > 0 { "Some of it was poured twice." } else { "Come even closer for more stars." } });
    }
    this.draw_demo();
    this.draw_talk();
}

/* ---- A demo: it lets go once what's in the air will reach the line ---- */
fn demo_tour() { [14, 28, 10, 24, 32] }
fn demo_frame(seconds) {
    if this.demo_trek(seconds, this.phase == "won") { return; }
    if !this.can_pour() { this.auto.pour = false; this.auto.wait = 0.2; return; }
    if this.phase == "ready" && this.auto.pour != true { if this.auto.job != this.job { this.auto.job = this.job; this.auto.wait = 1.0; return; } this.auto.pour = true; return; }
    if this.auto.pour != true { return; }
    let kind = kind_of(this.job_now()); let from = this.job_from();
    let lands = this.level + this.flow * kind[3] / 13.5; for d in this.air { lands += d[1]; }
    if from + (lands - from) * kind[5] >= this.job_now()[1] - 0.002 { this.auto.pour = false; }
}
// The finger that pours
fn draw_demo() {
    if !demo() || this.auto == () { return; }
    if !this.on_map() && this.can_pour() { draw_finger(0.88, 1.2, if this.auto.pour == true { 1.0 } else { 0.0 }); }
    this.draw_demo_plan("light");
}
