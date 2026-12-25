// Goo Tower. Places are in blocks, with 7.2 across the view: x from the middle, and y down from the top of the stand.
// `things` are what `physics` moves: the stands first, then the blocks that were dropped.

fn across() { 7.2 }

// Each kind's width and height. Kind 3 is a ball.
fn shape(k) { [[1.15, 1.15], [2.0, 0.85], [0.85, 1.7], [1.1, 1.1], [1.55, 1.55], [2.7, 0.65]][k] }

fn start(puzzle) {
    let game = #{ stage: 1, things: [], stands: 1, goals: [], queue: [], held: -1, turned: false, x: 0.0, aim: false, wait: 0.0, still: 0.0, hearts: 3, lift: 0.0, phase: "play", glue: 0, neat: 0, got: #{}, trek: new_trek() };
    game.set_stage();
    game
}

// Its map, with ten levels to a page. Past the last page they just count on
fn journey() { let pages = []; for i in 0..4 { pages.push("Levels " + (i * 10 + 1) + " to " + (i * 10 + 10)); } #{ pages: pages, each: 10, called: "Level", daily: false, back: "Back" } }
fn begin(n) { this.stage = n; this.set_stage(); }
// A game kept from before there was a map has the stars it won since they were counted, and one for each level before that
fn catch_up() {
    if this.trek != () { return; }
    this.trek = new_trek();
    let got = this.got ?? #{};
    this.trek.reached = this.stage + if this.phase == "won" { 1 } else { 0 };
    for i in 1..this.trek.reached { this.trek.stars.push(got["" + i] ?? 1); }
}

// Which blocks there are, and what they stand on. (See Levels in Fabric Creator Web)
fn make(plan) {
    let n = plan.number;
    // Each shape comes along by itself first
    let kinds = switch n { 1 => [0, 1], 2 => [1, 2], 3 => [0, 1, 3], 4 => [0, 1, 4], 5 => [2, 5, 0], _ => () };
    if kinds == () {
        // Something wide to build on, one or two others, and now and then the round goo (never from a swinging crane)
        kinds = [if random(2) == 0 { 1 } else { 5 }];
        let others = shuffled([0, 1, 2, 4, 5].filter(|k| k != kinds[0]));
        for i in 0..(if n > 8 && random(2) == 0 { 3 } else { 2 }) { kinds.push(others[i]); }
        if plan.ball && n % 5 != 3 { kinds.push(3); }
    }
    let wide = plan.wide;
    let side = if random(2) == 0 { 1 } else { -1 };
    // [middle, width, how far its top is below the first one's]
    let stands = switch if n < 4 { "one" } else { plan.stand } {
        "two" => [[-1.55, 2.1, 0.0], [1.55, 2.1, 0.0]],
        "big and small" => [[side * -1.05, 2.9, 0.0], [side * 1.95, 1.6, 0.0]],
        "step" => [[side * -0.95, 2.3, 0.0], [side * 1.3, 2.2, 0.65]],
        "valley" => [[-1.85, 1.3, 0.0], [0.0, 2.4, 0.65], [1.85, 1.3, 0.0]],
        "three" => [[-2.1, 1.55, 0.0], [0.0, 1.55, 0.0], [2.1, 1.55, 0.0]],
        _ => [[0.0, wide, 0.0]]
    };
    #{ kinds: kinds, stands: stands }
}

// What's special about a level: wind that blows a block aside as it falls, or a crane that swings it. Each comes back every five levels
fn twist() { if this.stage < 6 { "" } else { switch this.stage % 5 { 1 => "wind", 3 => "swing", _ => "" } } }
// (It turns round every third block)
fn wind() { if this.twist() == "wind" { if (this.things.len() - this.stands) / 3 % 2 == 0 { 0.85 } else { -0.85 } } else { 0.0 } }
fn sway() { if this.twist() == "swing" { sin((this.clock ?? 0.0) * 1.9) * 0.75 } else { 0.0 } }

fn set_stage() {
    let n = this.stage;
    let level = make_level(n);
    let kinds = level.kinds;
    let much = min(5 + n / 2, 12);
    this.goals = [];
    for i in 0..kinds.len() {
        // (Only ever one ball, since hardly anything rests on it)
        let count = much / kinds.len() + (if i < much % kinds.len() { 1 } else { 0 });
        this.goals.push(#{ k: kinds[i], want: if kinds[i] == 3 { 1 } else { count } });
    }
    let all = [];
    for g in this.goals { for i in 0..g.want { all.push(g.k); } }
    // The round goo comes last.
    this.queue = shuffled(all.filter(|k| k != 3));
    this.queue += all.filter(|k| k == 3);
    this.things = [];
    for s in level.stands { this.things.push(#{ x: s[0], y: 0.3 + s[2], w: s[1], h: 0.6, fixed: true, grip: 0.9 }); }
    this.stands = this.things.len();
    this.hearts = 3;
    this.clock = 0.0;
    this.fresh = false;
    this.glued = false;
    // From level 3, a spark hangs to one side, and glue is in it
    this.spark = if n < 3 { () } else { #{ x: if n % 2 == 0 { 1.0 } else { -1.0 }, y: -2.7 - (n % 3) * 0.45 } };
    this.lift = 0.0;
    this.x = 0.0;
    this.phase = "play";
    this.wait = 0.0;
    this.still = 0.0;
    this.held = -1;
    this.take_next();
}

fn take_next() {
    this.turned = false;
    this.held = if this.queue.len() > 0 { this.queue.remove(0) } else { -1 };
}

fn count_on(k) {
    let n = 0;
    for t in this.things { if t.k == k { n += 1; } }
    n
}

fn size_held() {
    let s = shape(this.held);
    if this.turned { [s[1], s[0]] } else { s }
}

// The highest place anything reaches, not counting what's still falling
fn top() {
    let top = 0.0;
    for t in this.things { if t.k != () && t.touches != () && t.touches.len() > 0 { top = min(top, t.y - max(t.w, t.h) / 2.0); } }
    top
}

fn held_y() { this.top() - 2.1 }

/* ---- Playing ---- */

fn place(x) {
    let half = this.size_held()[0] / 2.0;
    this.x = limit((x - 0.5) * across(), half - 3.5, 3.5 - half);
}

fn ready() { this.phase == "play" && this.held >= 0 && this.wait <= 0.0 }

fn on_press(x, y) {
    if this.on_map() || this.phase == "won" { return false; }
    if this.phase != "play" { this.go_on(); return true; }
    if !this.ready() { return true; }
    this.aim = true;
    this.place(x);
    true
}
fn on_move(x, y) { if this.aim { this.place(x); } true }
fn on_release(x, y) { if this.aim { this.aim = false; this.place(x); this.drop_it(); } true }

fn on_button(id) { if id == "glue" { this.glue_it(); } else { this.turn_it(); } true }
fn shows(id) { !this.on_map() && (id != "glue" || ((this.glue ?? 0) > 0 && this.phase == "play")) }

// Glued, a block stays just where it lands, and carries whatever comes on top
fn glue_it() {
    if !this.ready() || (this.glue ?? 0) < 1 { return; }
    this.glued = !(this.glued ?? false);
    sound("glue");
}

fn turn_it() {
    if !this.ready() || this.held == 3 { return; }
    this.turned = !this.turned;
    this.place(this.x / across() + 0.5);
    sound("turn");
}

fn on_key(key) {
    if this.on_map() { return this.trek_key(key); }
    if key == "m" { for s in this.spots() { if s.id == "map" { return this.on_spot("map"); } } return false; }
    if this.phase == "won" { return if key == " " || key == "Enter" { this.on_spot("on") } else { false }; }
    if this.phase != "play" { if key == " " || key == "Enter" { this.go_on(); return true; } return false; }
    switch key {
        "ArrowLeft" | "a" => this.place((this.x - 0.22) / across() + 0.5),
        "ArrowRight" | "d" => this.place((this.x + 0.22) / across() + 0.5),
        "ArrowUp" | "w" => this.turn_it(),
        "g" => this.glue_it(),
        " " | "Enter" | "ArrowDown" | "s" => { if this.ready() { this.drop_it(); } }
        _ => return false
    }
    true
}

// The map is there before the first block of a level, and with the stars after the last
fn map_button() { #{ id: "map", x: 0.655, y: 0.212, w: 0.095, h: 0.095, label: "Map of the levels" } }
fn untouched() { this.phase == "play" && this.held >= 0 && this.things.len() == this.stands && this.hearts == 3 }
fn buttons() { [["on", "Next", "Next level"], ["again", "Again", "Build this one again"], ["map", "Map"]] }
fn spots() {
    this.catch_up();
    if this.on_map() { this.trek_spots() } else if this.phase == "won" { card_spots(this.buttons()) } else if this.untouched() { [map_button()] } else { [] }
}
fn on_spot(id) {
    if this.on_map() { return this.trek_spot(id); }
    sound("tap");
    this.trek.level = this.stage;
    if id == "map" { this.aim = false; this.open_trek(); return "keep"; }
    this.trek_play(this.stage + if id == "on" { 1 } else { 0 })
}

fn drop_it() {
    let s = this.size_held();
    this.things.push(#{ k: this.held, x: this.x + this.sway(), y: this.held_y(), w: s[0], h: s[1], ball: this.held == 3, angle: 0.0, vx: 0.0, vy: 0.0, spin: 0.0, bounce: 0.12, grip: if this.held == 3 { 1.0 } else { 0.85 }, side: this.turned, landed: false });
    if this.glued ?? false { this.things[this.things.len() - 1].glue = true; this.glue -= 1; this.glued = false; }
    this.fresh = true;
    this.held = -1;
    this.wait = 0.75;
    this.still = 0.0;
    sound("drop");
}

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    if demo() { this.demo_build(seconds); }
    this.catch_up();
    if this.on_map() { return false; }
    if this.phase != "play" { return false; }
    if this.wait > 0.0 {
        this.wait -= seconds;
        if this.wait <= 0.0 { this.take_next(); if this.held >= 0 { this.place(this.x / across() + 0.5); } }
    }
    let to = max(-this.top() - 3.1, 0.0);
    let moving = abs(to - this.lift) > 0.01;
    this.lift += (to - this.lift) * min(seconds * 4.0, 1.0);
    if this.twist() != "" { this.clock = (this.clock ?? 0.0) + seconds; moving = true; }
    // (A tower that has come to rest is left alone until something is dropped)
    if this.still < 1.0 {
        moving = true;
        let wind = this.falling_wind();
        this.things = physics(this.things, 13.0, seconds);
        let fastest = 0.0;
        let i = this.stands;
        while i < this.things.len() {
            let t = this.things[i];
            if !t.landed && t.touches.len() > 0 { this.things[i].landed = true; sound("land"); }
            else if !t.landed && wind != 0.0 { this.things[i].x += wind * seconds; }
            if t.glue == true && t.landed && !(t.fixed ?? false) { this.things[i].fixed = true; this.things[i].vx = 0.0; this.things[i].vy = 0.0; this.things[i].spin = 0.0; sound("glue"); }
            if t.landed && this.spark != () && this.reaches(t, this.spark) { this.take_spark(); }
            if t.y > 2.6 {
                this.things.remove(i);
                this.lose_one(t);
                if this.phase != "play" { return true; }
                continue;
            }
            if t.ball && t.touches.len() > 0 {
                // Soft goo doesn't roll for long.
                this.things[i].vx *= 1.0 - 4.0 * seconds;
                this.things[i].spin *= 1.0 - 4.0 * seconds;
            }
            fastest = max(fastest, max(distance(0, 0, t.vx, t.vy), abs(t.spin) / 60.0));
            i += 1;
        }
        this.still = if fastest < 0.09 { this.still + seconds } else { 0.0 };
        if (this.fresh ?? false) && this.still > 0.2 && this.held < 0 || (this.fresh ?? false) && this.still > 0.35 { this.fresh = false; this.look_neat(); }
    }
    if this.still >= 1.0 && this.held < 0 && this.queue.len() == 0 && this.wait <= 0.0 {
        this.phase = "won";
        let got = this.got ?? #{}; let name = "" + this.stage;
        if (got[name] ?? 0) < this.earned() && got.len() < 2000 { got[name] = this.earned(); }
        this.got = got;
        this.trek.level = this.stage; this.trek_won(this.earned());
        sound("win");
        for i in 0..6 { burst(0.15 + i * 0.14, 0.5 + (i % 2) * 0.2, "k" + i, 16); }
        return true;
    }
    moving || this.wait > 0.0
}

// (A block falls with the wind it was dropped in)
fn falling_wind() { if this.twist() != "wind" { 0.0 } else if (this.things.len() - 1 - this.stands) / 3 % 2 == 0 { 0.85 } else { -0.85 } }

fn reaches(t, at) {
    let a = t.angle * 0.01745; let dx = at.x - t.x; let dy = at.y - t.y;
    abs(dx * cos(a) + dy * sin(a)) < t.w / 2.0 + 0.22 && abs(dy * cos(a) - dx * sin(a)) < t.h / 2.0 + 0.22
}
fn take_spark() {
    let x = view_x(this.spark.x); let y = this.view_y(this.spark.y);
    this.spark = ();
    this.more_glue("Glue!", x, y);
    burst(x, y, "star", 14);
}
fn more_glue(words, x, y) {
    this.glue = min((this.glue ?? 0) + 1, 9);
    sound("star");
    rise(words, limit(x, 0.2, 0.8), limit(y, 0.5, 1.3), 0.075, "ink");
}

// A block right over the middle of the one below it is neat, and three of those make a drop of glue
fn look_neat() {
    let t = this.things[this.things.len() - 1];
    if t.k == () || t.ball || (t.touches ?? []).is_empty() || abs(sin(t.angle * 0.0349066)) > 0.12 { return; }
    let over = false;
    for i in t.touches { if i >= 0 && i < this.things.len() { let u = this.things[i]; if u.y > t.y + 0.2 && abs(u.x - t.x) < 0.17 { over = true; } } }
    if !over { return; }
    this.neat = (this.neat ?? 0) + 1;
    let x = view_x(t.x); let y = this.view_y(t.y);
    burst(x, y, "star", 6);
    if this.neat >= 3 { this.neat = 0; this.more_glue("Neat! Glue!", x, y - 0.1); } else { sound("neat"); rise("Neat!", limit(x, 0.2, 0.8), y - 0.1, 0.06, "ink"); }
}

fn earned() { if this.hearts > 2 { 3 } else if this.hearts > 0 { 2 } else { 1 } }

// Hearts are only for the stars. With none left, building goes on, and every other block that falls brings glue
fn lose_one(t) {
    if this.hearts > 0 { this.hearts -= 1; this.slips = 0; if this.hearts == 0 { this.more_glue("Here, some glue!", 0.5, 0.9); } }
    else { this.slips = (this.slips ?? 0) + 1; if this.slips % 2 == 0 && (this.glue ?? 0) < 1 { this.more_glue("Here, some glue!", 0.5, 0.9); } }
    let at = this.queue.index_of(3);
    if t.k == 3 || at < 0 { this.queue.push(t.k); } else { this.queue.insert(at, t.k); }
    if this.held < 0 && this.wait <= 0.0 { this.wait = 0.4; }
    shake(0.4);
    sound("ouch");
    burst(limit(0.5 + t.x / across(), 0.05, 0.95), 1.5, "k" + t.k, 14);
}

fn go_on() {
    // (A game kept from when a level could be lost goes on with what was built)
    if this.phase == "lost" { this.phase = "play"; this.still = 0.0; if this.held < 0 { this.wait = 0.4; } this.more_glue("Here, some glue!", 0.5, 0.9); return; }
    this.trek.level = this.stage;
    this.trek_play(this.stage + if this.phase == "won" { 1 } else { 0 });
}

fn finished() { false }

fn status() {
    this.catch_up();
    if this.on_map() { return "The map. " + counted(this.trek_total(), "star") + " so far"; }
    let left = this.queue.len() + (if this.held >= 0 { 1 } else { 0 });
    let twist = switch this.twist() { "wind" => if this.wind() > 0.0 { " Wind to the right." } else { " Wind to the left." }, "swing" => " The crane swings.", _ => "" };
    "Level " + this.stage + "." + twist + " " + counted(left, "block") + " left. Hearts: " + this.hearts + (if (this.glue ?? 0) > 0 { ". Glue: " + this.glue } else { "" })
}

/* ---- A demo ---- */

// Each block is moved over the lowest place that carries it well, turned when it lies better that way, and dropped. It begins at the fifth
// level, and again after ten
fn demo_build(seconds) {
    if this.auto == () || this.stage > 14 { this.demo_fresh(); this.stage = 5; this.set_stage(); this.auto = #{ t: 0.0 }; }
    if this.demo_wait(seconds, this.phase != "play", 3.5) { this.go_on(); }
    if !this.ready() || (this.queue.len() + 1 < 99 && this.still < 0.35 && this.things.len() > this.stands) { return; }
    if this.auto.to == () {
        // (One of the places is tried out each moment, so none takes long: the dozen that look best, and the rest while nothing holds)
        if this.auto.ways == () { this.auto.ways = this.demo_places(); this.auto.best = 99.0; this.auto.tried = 0; this.auto.like = [0.0, false]; this.aim = true; return; }
        if this.auto.ways.len() > 0 && (this.auto.tried < 12 || this.auto.best > 0.4) {
            this.auto.tried += 1;
            let way = this.auto.ways.remove(0); let bad = this.demo_try(way) - way[2] * 0.15;
            // (Not where one like it has just fallen)
            let last = this.auto.last; if last != () && this.hearts < this.auto.had && last[1] == way[1] && abs(last[0] - way[0]) < 0.6 { bad += 2.0; }
            if bad < this.auto.best { this.auto.best = bad; this.auto.like = way; }
            return;
        }
        this.auto.to = this.auto.like; this.auto.ways = (); this.auto.rest = 0.0;
    }
    let to = this.auto.to;
    // (Against the wind, and as the crane swings through the middle)
    let s = this.size_held(); let half = s[0] / 2.0;
    if this.auto.at == () { this.auto.at = limit(to[0] - this.wind() * sqrt(2.0 * max(to[3] - s[1] / 2.0 - this.held_y(), 0.1) / 13.0), half - 3.5, 3.5 - half); }
    if to[1] != this.turned { this.auto.rest += seconds; if this.auto.rest > 0.4 { this.turn_it(); this.auto.rest = 0.0; } return; }
    let by = this.auto.at - this.x;
    if abs(by) > 0.01 { this.x += limit(by, -4.5 * seconds, 4.5 * seconds); return; }
    this.auto.rest += seconds;
    if this.auto.rest > 0.45 && abs(this.sway()) < 0.06 { this.aim = false; this.auto.last = to; this.auto.had = this.hearts; this.drop_it(); this.auto.to = (); this.auto.at = (); }
}
// The best places for the block that's held, as [x, turned, how good it looks, how high]
fn demo_places() {
    let s = shape(this.held); let all = [];
    for turned in if this.held == 3 || s[0] == s[1] { [false] } else { [false, true] } {
        let w = if turned { s[1] } else { s[0] }; let h = if turned { s[0] } else { s[1] };
        for i in 0..29 {
            let x = -3.08 + i * 0.22;
            if abs(x) + w / 2.0 > 3.5 { continue; }
            // How high it would lie, and how much of it on either side lies on something that high.
            // (Measured a little wider than it is, as it would tip over on the edge of the next one)
            let tops = [];
            for k in 0..7 {
                let px = x + (k - 3) * (w + 0.06) * 0.167; let top = 9.0;
                for t in this.things { let half = if t.k == () { t.w / 2.0 } else { let a = t.angle * 0.01745; (abs(cos(a)) * t.w + abs(sin(a)) * t.h) / 2.0 }; if abs(t.x - px) < half { let tall = if t.k == () { t.h / 2.0 } else { let a = t.angle * 0.01745; (abs(cos(a)) * t.h + abs(sin(a)) * t.w) / 2.0 }; top = min(top, t.y - tall); } }
                tops.push(top);
            }
            let high = 9.0; for t in tops { high = min(high, t); }
            if high > 8.0 { continue; }
            let left = 0; let right = 0; for k in 0..7 { if tops[k] - high < 0.09 { if k < 3 { left += 1; } else if k > 3 { right += 1; } } }
            let good = high * 1.2 + min(left, right) * 1.3 + (left + right) * 0.25 - h * 0.35 - abs(x) * 0.05;
            all.push([x, turned, good, high]);
        }
    }
    all.sort(|a, b| if a[2] > b[2] { -1 } else if a[2] < b[2] { 1 } else { 0 });
    all
}
// How much would move, were it dropped there
fn demo_try(way) {
    let s = shape(this.held); let w = if way[1] { s[1] } else { s[0] }; let h = if way[1] { s[0] } else { s[1] };
    let all = this.things; let ball = this.held == 3;
    all.push(#{ k: this.held, x: way[0], y: way[3] - h / 2.0 - 0.2, w: w, h: h, ball: ball, angle: 0.0, vx: 0.0, vy: sqrt(max(way[3] - h / 2.0 - 0.2 - this.held_y(), 0.3) * 26.0), spin: 0.0, bounce: 0.12, grip: if ball { 1.0 } else { 0.85 }, side: way[1], landed: false });
    for i in 0..45 { all = physics(all, 13.0, 0.04); if ball { let n = all.len() - 1; all[n].vx *= 0.84; all[n].spin *= 0.84; } }
    let bad = 0.0;
    for i in this.stands..all.len() {
        let t = all[i]; let was = if i < this.things.len() { this.things[i] } else { #{ x: way[0], angle: 0.0, y: t.y } };
        bad += abs(t.x - was.x) + abs(t.y - was.y) + distance(0, 0, t.vx, t.vy); if !ball || i < this.things.len() { bad += abs(t.angle - was.angle) / 40.0; }
    }
    bad
}

/* ---- Drawing. The scene is flat on: its x is the view's x - 0.5, and its y is 0.8 - the view's y. ---- */

fn view_x(x) { 0.5 + x / across() }
fn view_y(y) { 1.24 + (y + this.lift) / across() }

fn solid_at(kind, x, y, z, w, h, d, round, color, look) {
    let map = #{ x: x - 0.5, y: 0.8 - y, z: z, w: w, h: h, d: d, round: round, color: color, look: look };
    if kind == "ball" { solid_ball(map); } else { solid_block(map); }
}

fn draw_block(name, k, x, y, w, h, angle, scale, mood) { draw_glued(name, k, x, y, w, h, angle, scale, mood, false); }
fn draw_glued(name, k, x, y, w, h, angle, scale, mood, glue) {
    if glue {
        // A skirt of green goo around its foot, whichever way it's turned
        let a = angle * 0.01745;
        solid_block(#{ x: x - 0.5 - sin(a) * h * scale * 0.42, y: 0.8 - y - cos(a) * h * scale * 0.42, z: 0, w: w * scale + 0.028, h: h * scale * 0.24, d: 0.7 * scale + 0.028, round: 0.03, roll: angle, color: "glue", look: "jelly" });
    }
    let map = #{ x: x - 0.5, y: 0.8 - y, z: 0, w: w * scale, h: h * scale, d: 0.7 * scale, round: 0.2 * scale, roll: angle, color: fade("k" + k, 0.9), look: "jelly" };
    if k == 3 { map.d = map.w; solid_ball(map); } else { solid_block(map); }
    let face = min(min(w, h) * 0.78, 0.85) * scale;
    face = face * 1.7;
    goo(#{ name: name, body: false, loose: 0, x: x - face / 2.0, y: y - face * 0.5, size: face, turn: angle, color: "k" + k, mood: mood });
}

// What the tower stands on: more of it, already built, down past the bottom of the view. Its top row fills the stand.
fn draw_base(i, t) {
    let top = t.y - t.h / 2.0;
    for r in 0..7 {
        let high = if r == 0 { t.h } else { [0.0, 1.05, 0.7, 1.2, 0.65, 1.05, 0.8][r] };
        let wide = if r == 0 { t.w } else { t.w * [0.0, 0.8, 0.95, 0.72, 0.9, 0.78, 0.92][r] };
        let many = max((wide / high / (if high > 0.9 { 1.25 } else { 2.6 }) + 0.5).to_int(), 1);
        for n in 0..many {
            let k = [5, 0, 1, 4, 2][(i * 2 + r + n * 3) % 5];
            draw_block("base" + i + "-" + r + "-" + n, k, view_x(t.x - wide / 2.0 + wide * (n + 0.5) / many), this.view_y(top + high / 2.0), wide / many, high, 0.0, 1.0 / across(), "happy");
        }
        top += high;
    }
}

fn theme() { #{ button_ink: "ink" } }
fn draw() {
    camera_flat(0, 0, 10, 0, 0, 0, 1);
    sky("sky", "haze");
    let low = this.lift / across();
    // Hills further away move less as the tower goes up
    solid_at("ball", 0.15, 1.62 + low * 0.3, -4, 1.0, 0.9, 0.5, 0, "leaves", "grass");
    solid_at("ball", 0.9, 1.66 + low * 0.3, -4.5, 1.1, 1.1, 0.5, 0, "grass", "grass");
    for i in 0..5 {
        let x = [0.04, 0.17, 0.8, 0.9, 0.99][i];
        let y = [1.2, 1.17, 1.13, 1.1, 1.16][i] + low * 0.3;
        solid_tree(#{ x: x - 0.5, y: 0.69 - y, z: -2.5, w: 0.15, h: 0.22, color: "leaves", trunk: "dark_wood", seed: i });
    }
    solid_at("ball", 0.5, 1.75 + low, -1.5, 1.6, 0.6, 0.6, 0, "grass", "grass");
    // (And past the view's sides and bottom, for full screen)
    for i in 0..6 {
        let x = [-2.0, -1.2, -0.5, 1.6, 2.3, 3.1][i];
        solid_at("ball", x, [1.75, 1.66, 1.78, 1.74, 1.62, 1.78][i] + low * 0.3, -4.2 + (i % 2) * 0.3, 1.3, 1.0, 0.5, 0, if i % 2 == 0 { "leaves" } else { "grass" }, "grass");
        for j in 0..2 {
            let y = [1.75, 1.66, 1.78, 1.74, 1.62, 1.78][i] - 0.57 + j * 0.015 + low * 0.3;
            solid_tree(#{ x: x - 0.6 + j * 0.25, y: 0.69 - y, z: -2.5, w: 0.15, h: 0.22, color: "leaves", trunk: "dark_wood", seed: i * 2 + j + 7 });
        }
    }
    solid_at("block", 0.5, 3.1 + low * 0.3, -3.5, 7.0, 2.6, 0.2, 0, "grass", "grass");
    if this.on_map() { this.draw_trek(); return; }

    for i in 0..this.stands {
        let t = this.things[i];
        this.draw_base(i, t);
    }
    let scale = 1.0 / across();
    for i in this.stands..this.things.len() {
        let t = this.things[i];
        let fast = distance(0, 0, t.vx, t.vy) > 1.2 || abs(t.spin) > 50.0;
        draw_glued("block" + i, t.k, view_x(t.x), this.view_y(t.y), t.w, t.h, t.angle, scale, if fast { "worried" } else { "happy" }, t.glue == true);
    }
    if this.spark != () {
        let x = view_x(this.spark.x); let y = this.view_y(this.spark.y) + wave(0.5, 0) * 0.008;
        glow(x - 0.03, y - 0.03, 0.06, 0.06, 0.05, fade("star", 0.7));
        sign("star", x - 0.045, y - 0.045, 0.09, 0.09, "star", wave(0.4, 1) * 8.0);
        picture("glue", x - 0.016, y - 0.018, 0.032, 0.036, "glue", 0);
    }
    if this.twist() == "wind" && this.phase == "play" {
        // Streaks that cross the way the wind blows
        let way = if this.wind() > 0.0 { 1.0 } else { -1.0 };
        for i in 0..5 { let part = ((this.clock ?? 0.0) * 0.3 + i * 0.37) % 1.0; let x = if way > 0.0 { part * 1.3 - 0.15 } else { 1.15 - part * 1.3 }; let y = 0.42 + i * 0.13; line(x, y, x + way * 0.12, y, 0.008, fade("light", 0.75)); line(x + way * 0.12, y, x + way * 0.095, y - 0.02, 0.008, fade("light", 0.75)); line(x + way * 0.12, y, x + way * 0.095, y + 0.02, 0.008, fade("light", 0.75)); }
    }
    if this.held >= 0 && this.phase == "play" {
        let s = this.size_held();
        let y = this.view_y(this.held_y());
        let w = s[0] * scale;
        let under = y + s[1] * scale / 2.0;
        // The way down, as far as the first thing it would land on
        let land = 1.215 + low;
        let at = this.x + this.sway(); let wind = this.wind();
        for t in this.things {
            if abs(t.x - at - wind * 0.45) < (t.w + s[0]) / 2.0 - 0.02 { let top = this.view_y(t.y) - t.h * scale / 2.0; if top > under - 0.01 { land = min(land, top); } }
        }
        let tall = max(land - under, 0.0);
        let x = view_x(at);
        // (How far the wind takes it by then, which grows slower than the way down, as it falls faster and faster)
        let aside = wind * sqrt(2.0 * tall * across() / 13.0) / across();
        if wind == 0.0 { plain_rect(x - w / 2.0, under, w, tall, fade("k" + this.held, 0.16)); }
        let dots = (tall / 0.034).to_int();
        for side in [-1, 1] { for i in 0..dots { plain_oval(x + side * w / 2.0 - 0.005 + aside * sqrt((i + 0.5) / dots), under + 0.012 + i * 0.034, 0.01, 0.01, fade("k" + this.held, 0.75)); } }
        rect(x + aside - w / 2.0, land - 0.012, w, 0.012, 0.006, "k" + this.held);
        // The crane's rope and hook
        if this.twist() == "swing" { let hook = y - s[1] * scale / 2.0; let from = max(hook - 1.3, 0.2); let part = (hook - 0.02 - from) / 1.28; if part > 0.0 { line(x + (view_x(this.x) - x) * part, from, x, hook - 0.02, 0.009, "dark_wood"); } oval(x - 0.02, hook - 0.035, 0.04, 0.04, "button"); }
        draw_glued("held", this.held, x, y, s[0], s[1], 0.0, scale, "happy", this.glued ?? false);
    }

    /* Over the scene */
    rect(0.03, 0.03, 0.72, 0.17, 0.04, "panel");
    text("Level " + this.stage, 0.39, 0.063, 0.046, "ink");
    let wide = 0.72 / this.goals.len();
    for i in 0..this.goals.len() {
        let g = this.goals[i];
        let x = 0.03 + wide * (i + 0.5);
        let s = shape(g.k);
        let big = 0.062 / max(s[0], s[1]);
        let r = if g.k == 3 { 0.031 } else { 0.012 };
        rect(x - 0.034 - s[0] * big / 2.0, 0.14 - s[1] * big / 2.0, s[0] * big, s[1] * big, r, "k" + g.k);
        let on = this.count_on(g.k);
        text("" + on + "/" + g.want, x + 0.04, 0.142, 0.042, if on >= g.want { "done" } else { "ink" });
    }
    rect(0.79, 0.03, 0.18, 0.39, 0.04, "panel");
    text("Next", 0.88, 0.06, 0.04, "ink");
    for i in 0..min(this.queue.len(), 3) {
        let k = this.queue[i];
        let s = shape(k);
        let big = if i == 0 { 0.05 } else { 0.036 };
        rect(0.88 - s[0] * big / 2.0, 0.145 + i * 0.1 - s[1] * big / 2.0, s[0] * big, s[1] * big, if k == 3 { big / 2.0 } else { 0.012 }, "k" + k);
    }
    if this.queue.len() > 3 { text("+" + (this.queue.len() - 3), 0.88, 0.391, 0.034, "ink"); }
    for i in 0..3 { picture("heart", 0.04 + i * 0.075, 0.215, 0.066, 0.066, if i < this.hearts { "heart" } else { "slot" }, 0); }

    // How close the next drop of glue is, and how many there are
    for i in 0..3 { picture("glue", 0.3 + i * 0.05, 0.225, 0.04, 0.048, if i < (this.neat ?? 0) { "glue" } else { "slot" }, 0); }
    if this.untouched() {
        // (Its own colors, as the usual ones can't be seen on this game's yellow)
        let b = map_button(); rect(b.x, b.y, b.w, b.h, 0.031, "button");
        tube([[b.x + 0.024, b.y + 0.071], [b.x + 0.051, b.y + 0.055], [b.x + 0.037, b.y + 0.037], [b.x + 0.071, b.y + 0.024]], 0.011, "ink");
        for i in 0..2 { plain_oval(b.x + [0.011, 0.059][i], b.y + [0.058, 0.011][i], 0.025, 0.025, "ink"); }
    }
    if this.shows("glue") { rect(0.15, 1.345, 0.075, 0.075, 0.0375, "panel"); text("" + this.glue, 0.1875, 1.383, 0.05, "ink"); }

    if this.phase != "play" {
        let won = this.phase == "won";
        let next = switch (this.stage + 1) % 5 { 1 => "Next: a windy day", 3 => "Next: a swinging crane", _ => () };
        draw_card(#{ title: if won { "Level " + this.stage + " done!" } else { "It fell down" }, good: won, stars: if won { this.earned() } else { () }, says: if won && this.stage > 4 { next } else { () }, goo: if won { "k0" } else { "k1" } }, if won { this.buttons() } else { [["", "Keep building"]] });
    }
}
