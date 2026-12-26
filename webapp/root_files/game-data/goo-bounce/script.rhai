// Goo Bounce. A night is a map in `content.nights`: goos [x, y, how fast it leaves its perch to the right], beds [x, y] in the
// same order, how many nets (trampolines) there are, three lights, and what's in the way:
//   pillow x y wide high                            grump x y                    slide x y wide high right up every start
//   mobile x y long turn (degrees a second)         wind x y wide high right up
// `answer` has nets that bring everybody to bed when they drop `at` that many seconds into the 4 in which things come round.
//
// The room is 10 wide and 15 high, with Y going up. A net is [x1, y1, x2, y2].

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#10142ed0" } }
fn journey() {
    let names = []; for n in content("nights") { names.push(n.name); }
    #{ pages: content("pages"), each: 6, names: names, called: "Night", wild: "Dream", more: "On to the Dreams" }
}
fn goo_size() { 0.95 }
// Nobody can reach higher than this to put a net up
fn net_top() { 9.4 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, phase: "plan", night: #{}, nets: [], hits: [], fly: [], trace: [], lit: [], drops: 0, wait: 0.0, air: 0.0, version: 0, draft: (), from: (), hold: -1, part: "", moved: false,
        cursor: [5.0, 6.0, 0.0, 1], keys: false, clue: (), won: 0, why: "", bot: ()
    };
    game.trek.screen = "map";
    game.set_night(1);
    game.tell("start");
    game
}

/* ---- Nights ---- */

fn night_plan(n) { if n == 0 { make_level(7, today()) } else { make_level(n) } }

fn set_night(n) {
    this.night = night_plan(n);
    this.nets = []; this.hits = []; this.trace = []; this.drops = 0; this.clue = (); this.time = 0.0; this.lit = [false, false, false]; this.draft = (); this.hold = -1;
    this.cursor = [5.0, 6.0, 0.0, 1];
    this.on_perch(); this.changed_nets();
}
fn on_perch() { this.fly = []; for g in this.night.goos { this.fly.push(new_ball(g[0], g[1])); } this.phase = "plan"; }
fn new_ball(x, y) { #{ x: x * 1.0, y: y * 1.0, z: 0.0, vx: 0.0, vy: 0.0, vz: 0.0, size: goo_size(), touch: "", thing: -1, held: (), hit: 0.0, rest: false, on: false, nx: 0.0, ny: 1.0 } }
fn changed_nets() { this.version += 1; this.lay_out(); }
fn lay_out() { if new_course("dream", this.version) { course("dream", this.version, dream_of(this.night, this.nets)); } }

// A short net is taut, and a long one gives
fn net_long(n) { distance(n[0], n[1], n[2], n[3]) }
fn net_kind(n) { let long = net_long(n); if long < 1.7 { 0 } else if long < 2.5 { 1 } else { 2 } }

// What stands in a night, for the physics: beds first, then the nets, then the rest
fn dream_of(night, nets) {
    let solids = []; let winds = [];
    for b in night.beds { solids.push(#{ x: b[0], y: b[1] + 0.18, z: 0.0, w: 1.9, h: 0.36, d: 2.0, kind: "bed" }); }
    for n in nets { solids.push(#{ x: (n[0] + n[2]) / 2.0, y: (n[1] + n[3]) / 2.0, z: 0.0, w: net_long(n), h: 0.26, d: 2.0, roll: atan(n[2] - n[0], n[3] - n[1]) * 57.2958 - 90.0, kind: "net" + net_kind(n) }); }
    for b in night.beds { solids.push(#{ x: b[0], y: b[1] - 0.3, z: 0.0, w: 2.3, h: 0.5, d: 2.0, kind: "pillow" }); }
    for t in night.things {
        switch t[0] {
            "pillow" => solids.push(#{ x: t[1], y: t[2], z: 0.0, w: t[3], h: t[4], d: 2.0, kind: "pillow" }),
            "grump" => solids.push(#{ form: "ball", x: t[1], y: t[2], z: 0.0, w: 1.1, kind: "grump" }),
            "slide" => solids.push(#{ x: t[1], y: t[2], z: 0.0, w: t[3], h: t[4], d: 2.0, slide: [t[5], t[6], 0.0], every: t[7], start: t[8], kind: "pillow" }),
            "mobile" => solids.push(#{ x: t[1], y: t[2], z: 0.0, w: t[3], h: 0.4, d: 2.0, whirl: t[4], kind: "pillow" }),
            "wind" => winds.push(#{ x: t[1], y: t[2], z: 0.0, w: t[3], h: t[4], d: 4.0, push: [t[5], t[6], 0.0] }),
            _ => {}
        }
    }
    // (The walls of the room, and its ceiling)
    solids.push(#{ x: 5.0, y: 14.4, z: 0.0, w: 12.0, h: 1.0, d: 2.0, kind: "pillow" });
    for x in [-0.5, 10.5] { solids.push(#{ x: x, y: 10.0, z: 0.0, w: 1.0, h: 40.0, d: 2.0, kind: "pillow" }); }
    #{ pull: 14, solids: solids, winds: winds, kinds: #{ bed: #{ sticky: true }, grump: #{ sticky: true }, pillow: #{ slow: 1.5, bounce: 0.4 }, net0: #{ slow: 0.0, bounce: 0.0, kick: 12.6 }, net1: #{ slow: 0.0, bounce: 0.0, kick: 10.6 }, net2: #{ slow: 0.0, bounce: 0.0, kick: 8.6 } } }
}

/* ---- Falling and bouncing ---- */

fn drop() {
    if this.phase != "plan" { return; }
    this.phase = "fly"; this.air = 0.0; this.drops += 1; this.clue = (); this.trace = []; this.lit = [false, false, false]; this.why = "";
    for i in 0..this.fly.len() { this.fly[i].vx = this.night.goos[i][2] * 1.0; this.trace.push([]); }
    sound("drop");
}
fn on_frame(seconds) {
    if demo() { this.demo_step(min(seconds, 0.05)); }
    if this.trek.screen != "play" { this.time += seconds; return true; }
    this.lay_out();
    if this.talk_frame(seconds) { this.time += seconds; return true; }
    let step = min(seconds, 0.05);
    this.time += step;
    this.hits.retain(|h| this_young(h));
    for i in 0..this.hits.len() { this.hits[i][1] += step; }
    if this.keys { this.move_cursor(step); }
    switch this.phase {
        "fly" => this.fly_on(step),
        "back" => { this.wait -= step; if this.wait <= 0.0 { this.on_perch(); } }
        "asleep" => { this.wait -= step; if this.wait <= 0.0 { this.ended(); } }
        _ => {}
    }
    true
}
fn this_young(h) { h[1] < 0.7 }

fn fly_on(step) {
    this.air += step;
    let was = this.fly;
    this.fly = roll(this.fly, "dream", this.time, step);
    let left = 0;
    for i in 0..this.fly.len() {
        let b = this.fly[i];
        if was[i].held != () { continue; }
        if this.trace[i].len() < 90 && (this.air / 0.08).to_int() != ((this.air - step) / 0.08).to_int() { this.trace[i].push([b.x, b.y]); }
        for k in 0..3 { let l = this.night.lights[k]; if !this.lit[k] && distance(l[0], l[1], b.x, b.y) < 0.95 { this.lit[k] = true; sound("light"); splash(l[0], l[1], "star", 10); } }
        if b.touch.starts_with("net") {
            sound(if b.touch == "net0" { "boing2" } else { "boing" });
            this.hits.push([b.thing - this.night.beds.len(), 0.0]); splash(b.x, b.y - 0.4, "net", 7);
        } else if b.touch == "pillow" && b.hit > 1.5 { sound("thud"); }
        if b.touch == "bed" {
            if b.thing == i { sound("bed"); splash(b.x, b.y, "light", 12); continue; }
            this.missed("That's not my bed!"); return;
        }
        if b.touch == "grump" { shake(0.3); this.missed("What a bad dream!"); return; }
        if b.y < 1.3 { this.missed(""); return; }
        if b.rest || this.air > 16.0 { this.missed("Wide awake"); return; }
        left += 1;
    }
    if left == 0 { this.all_asleep(); }
}
// Back to the perch, with every net still there
fn missed(why) { this.phase = "back"; this.wait = 0.75; this.why = why; sound("back"); }

fn lights_lit() { let n = 0; for l in this.lit { if l { n += 1; } } n }
fn most_drops() { this.night.nets + 2 }
fn all_asleep() {
    let stars = 1 + if this.lights_lit() == 3 { 1 } else { 0 } + if this.drops <= this.most_drops() { 1 } else { 0 };
    this.won = stars; this.phase = "asleep"; this.wait = 1.7; this.draft = ();
    this.trek_won(stars);
    sound("win"); fireworks(["star", "net", "net3", "hero"], 0.4);
}
fn ended() { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } }
fn begin(n) { this.set_night(n); if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("page" + trek_page(n)); } }

/* ---- The demo: somebody who knows the way, taking their time ---- */

// `steps` is what's still to be done before the drop, `t` how long the present one has taken, and `later` a net that's drawn
// while the goo is in the air
fn demo_step(step) {
    if this.bot == () {
        this.bot = #{ steps: [], t: 0.0, later: (), looked: false, peek: 0 };
        // (It starts past the night the player would open next, so as not to give it away, and never plays today's)
        this.trek.reached += 1; this.trek.screen = "map"; this.trek.page = trek_page(this.trek.reached);
    }
    this.keys = false;
    this.bot.t += step;
    let t = this.bot.t;
    if this.talking() { if t > 1.4 + this.talk[this.said][1].len() * 0.02 { this.go_on(); this.bot.t = 0.0; } return; }
    if this.on_map() {
        // It looks over the next page once, then plays on
        let look = !this.bot.looked && this.trek.reached > 1 && this.trek.page < journey().pages.len() - 1;
        if look && this.bot.peek == 0 && t > 1.2 { this.trek_spot("after"); this.bot.peek = 1; this.bot.t = 0.0; }
        else if this.bot.peek == 1 { if t > 1.3 { this.trek_spot("before"); this.bot.peek = 2; this.bot.t = 0.0; } }
        else if t > 1.4 {
            this.bot.looked = true;
            this.demo_go("play");
        }
        return;
    }
    if this.trek.screen == "end" {
        // Every fourth night it goes back by way of the map
        if t > 2.4 { this.demo_go(if this.trek.level % 4 == 0 { "map" } else { "on" }); }
        return;
    }
    if this.phase == "fly" { this.demo_in_air(); return; }
    if this.phase != "plan" { this.bot.t = 0.0; return; }
    if this.bot.steps.len() == 0 { this.demo_think(); return; }
    let now = this.bot.steps[0];
    let done = false;
    switch now.act {
        "wait" => done = t >= now.long,
        "bulb" => { this.show_clue(); done = true; }
        "draw" => {
            done = t >= 1.0;
            this.demo_draw(now.net, t);
            if done { this.demo_put(now.net); }
        }
        "drag" => {
            let part = demo_ease(t / 0.9); let n = now.from;
            for i in 0..4 { n[i] += (now.net[i] - n[i]) * part; }
            this.hold = 0; this.part = "all"; this.moved = true; this.draft = n; this.from = [n[0], n[1]];
            if t >= 0.9 { this.nets[0] = now.net; this.demo_let_go(); sound("net"); this.changed_nets(); done = true; }
        }
        "tap" => { this.nets.remove(now.i); this.hits = []; sound("off"); this.changed_nets(); done = true; }
        "drop" => {
            // Things that move have to be where they were when the way was found
            let moving = this.night.things.some(|x| x[0] == "slide" || x[0] == "mobile");
            let to_go = ((this.night.at - this.time) % 4.0 + 4.0) % 4.0;
            if !moving { this.drop(); done = true; }
            else if to_go <= step { this.time += to_go; this.drop(); done = true; }
        }
        _ => done = true
    }
    if done { this.bot.steps.remove(0); this.bot.t = 0.0; }
}
fn demo_go(id) { this.trek_spot(id); this.bot.steps = []; this.bot.later = (); this.bot.peek = 0; this.bot.t = 0.0; }
fn demo_ease(t) { let t = limit(t, 0.0, 1.0); t * t * (3.0 - 2.0 * t) }
fn demo_draw(n, t) {
    let part = demo_ease(t);
    this.hold = -1; this.part = "new"; this.moved = true; this.from = [n[0], n[1]];
    this.draft = [n[0], n[1], n[0] + (n[2] - n[0]) * part, n[1] + (n[3] - n[1]) * part];
}
fn demo_let_go() { this.draft = (); this.from = (); this.hold = -1; this.moved = false; }
fn demo_put(n) { this.nets.push(n); this.demo_let_go(); this.clue = (); sound("net"); this.changed_nets(); }
fn demo_same(a, b) { distance(a[0], a[1], b[0], b[1]) < 0.01 && distance(a[2], a[3], b[2], b[3]) < 0.01 }

fn demo_in_air() {
    let later = this.bot.later;
    if later == () || this.air < later.start { this.bot.t = 0.0; return; }
    let part = (this.air - later.start) / later.long;
    this.demo_draw(later.net, part);
    if part >= 1.0 { this.demo_put(later.net); this.bot.later = (); }
}

// What to do on a night: take away what doesn't belong, put up what's missing, and drop. A night's first try also shows off
// one of the things a player can do
fn demo_think() {
    // (A night that won't be done, which shouldn't happen, is left behind)
    if this.drops >= 8 { if this.trek.level == 0 { this.open_trek(); this.bot.t = 0.0; } else { this.demo_go("on"); } return; }
    this.demo_let_go(); this.bot.later = ();
    let way = [];
    for n in this.night.answer { way.push(upright(tidy(n))); }
    // Missed twice: it feels its way to nets that are a little different
    if this.drops >= 2 {
        for k in 0..8 {
            let off = [];
            for n in way { let m = n; for j in 0..4 { m[j] += (random() - 0.5) * 0.3; } off.push(upright(tidy(m))); }
            if all_home(this.night, off, this.night.at) { way = off; break; }
        }
    }
    let steps = [#{ act: "wait", long: 0.9 }];
    let kept = [];
    let i = 0;
    for n in this.nets {
        if way.some(|w| demo_same(w, n)) { kept.push(n); i += 1; } else { steps.push(#{ act: "tap", i: i }); steps.push(#{ act: "wait", long: 0.4 }); }
    }
    let todo = way; todo.retain(|w| !kept.some(|n| demo_same(w, n)));
    let first = this.drops == 0 && this.nets.len() == 0 && todo.len() > 0;
    // A net the goo gets to late can wait until it's falling
    let late = -1; let when = 1.25;
    if this.drops == 0 {
        for k in 0..todo.len() {
            let n = todo[k]; let touch = 99.0;
            for g in 0..this.night.goos.len() {
                let points = trial(this.night, way, g, this.night.at).points;
                for p in 0..points.len() { if demo_near(n, points[p]) { touch = min(touch, p * 0.05); break; } }
            }
            if touch < 99.0 && touch > when { late = k; when = touch; }
        }
    }
    if late >= 0 { let long = min(when - 0.45, 1.0); this.bot.later = #{ net: todo[late], start: 0.15, long: long }; todo.remove(late); }
    if first && todo.len() > 0 {
        let n = todo[0];
        let side = if n[0] + n[2] > 10.0 { -0.9 } else { 0.9 };
        switch this.trek.level % 5 {
            2 => {
                // Tilted wrong, then turned by its end
                let off = tidy([n[0], n[1], n[2], n[3] + if n[3] > 8.4 { -0.8 } else { 0.8 }]);
                steps.push(#{ act: "draw", net: off }); steps.push(#{ act: "wait", long: 0.6 }); steps.push(#{ act: "drag", from: off, net: n });
                todo.remove(0);
            }
            0 => {
                // Put up to one side, then moved over by its middle
                let off = [n[0] + side, n[1], n[2] + side, n[3]];
                steps.push(#{ act: "draw", net: off }); steps.push(#{ act: "wait", long: 0.6 }); steps.push(#{ act: "drag", from: off, net: n });
                todo.remove(0);
            }
            4 => {
                // Second thoughts: tapped away and drawn again
                let up = if max(n[1], n[3]) > 8.2 { -1.1 } else { 1.1 };
                steps.push(#{ act: "draw", net: [n[0], n[1] + up, n[2], n[3] + up] }); steps.push(#{ act: "wait", long: 0.7 }); steps.push(#{ act: "tap", i: 0 }); steps.push(#{ act: "wait", long: 0.4 });
            }
            3 => { steps.push(#{ act: "bulb" }); steps.push(#{ act: "wait", long: 1.4 }); }
            _ => {}
        }
    }
    for n in todo { steps.push(#{ act: "draw", net: n }); steps.push(#{ act: "wait", long: 0.45 }); }
    steps.push(#{ act: "wait", long: 0.3 }); steps.push(#{ act: "drop" });
    this.bot.steps = steps; this.bot.t = 0.0;
}
// Whether a goo at a point would touch a net, or nearly
fn demo_near(n, p) {
    let dx = n[2] - n[0]; let dy = n[3] - n[1];
    let k = limit(((p[0] - n[0]) * dx + (p[1] - n[1]) * dy) / max(dx * dx + dy * dy, 0.01), 0.0, 1.0);
    distance(p[0], p[1], n[0] + dx * k, n[1] + dy * k) < goo_size() / 2.0 + 0.35
}

/* ---- Nets ---- */

// Kept in the room and no longer than a net can be
fn tidy(n) {
    for i in 0..4 { n[i] = limit((n[i] * 20.0).round() / 20.0, if i % 2 == 0 { 0.2 } else { 1.7 }, if i % 2 == 0 { 9.8 } else { net_top() }); }
    let long = net_long(n);
    if long > 3.3 { n[2] = n[0] + (n[2] - n[0]) * 3.3 / long; n[3] = n[1] + (n[3] - n[1]) * 3.3 / long; }
    // (From left to right, so its angle always reads the same way)
    n
}
fn upright(n) { if n[2] < n[0] { [n[2], n[3], n[0], n[1]] } else { n } }
fn long_enough(n) { let long = net_long(n); if long >= 1.2 { return n; } let x = (n[0] + n[2]) / 2.0; let y = (n[1] + n[3]) / 2.0; let k = 1.2 / max(long, 0.01); [x + (n[0] - x) * k, y + (n[1] - y) * k, x + (n[2] - x) * k, y + (n[3] - y) * k] }

// The net at a place, and whether it's one of its ends: [which, "a", "b", or "all"], or ()
fn net_at(x, y) {
    let best = (); let near = 0.75;
    for i in 0..this.nets.len() {
        let n = this.nets[i];
        let a = distance(n[0], n[1], x, y); let b = distance(n[2], n[3], x, y);
        let m = distance((n[0] + n[2]) / 2.0, (n[1] + n[3]) / 2.0, x, y) + 0.05;
        if m < near { near = m; best = [i, "all"]; }
        if a < near { near = a; best = [i, "a"]; }
        if b < near { near = b; best = [i, "b"]; }
    }
    best
}
fn place(x, y) { set_camera(); let g = this.in_room(x, y); [g[0], g[1]] }
// A press as a place in the room: the camera looks straight at it
fn in_room(x, y) { let a = on_screen(0.0, 7.5, 0.0); let b = on_screen(10.0, 7.5, 0.0); let by = 10.0 / (b.x - a.x); [(x - a.x) * by, 7.5 - (y - a.y) * by] }

fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.phase == "asleep" || (this.phase == "fly" && this.coming_home()) { return false; }
    let at = this.place(x, y);
    this.from = at; this.moved = false; this.keys = false; this.clue = ();
    let hit = this.net_at(at[0], at[1]);
    if hit != () { this.hold = hit[0]; this.part = hit[1]; this.draft = this.nets[this.hold]; } else { this.hold = -1; this.part = "new"; this.draft = (); }
    "keep"
}
fn on_move(x, y) {
    if this.from == () { return false; }
    let at = this.place(x, y);
    let f = this.from;
    if !this.moved && distance(f[0], f[1], at[0], at[1]) < 0.28 { return false; }
    this.moved = true;
    if this.part == "new" {
        if this.nets.len() >= this.night.nets { return "keep"; }
        this.draft = tidy([f[0], f[1], at[0], at[1]]);
    } else {
        let n = this.nets[this.hold]; let dx = at[0] - f[0]; let dy = at[1] - f[1];
        this.draft = switch this.part {
            "a" => { let t = tidy([n[2], n[3], n[0] + dx, n[1] + dy]); [t[2], t[3], t[0], t[1]] }
            "b" => tidy([n[0], n[1], n[2] + dx, n[3] + dy]),
            _ => { dx = limit(dx, 0.2 - min(n[0], n[2]), 9.8 - max(n[0], n[2])); dy = limit(dy, 1.7 - min(n[1], n[3]), net_top() - max(n[1], n[3])); [n[0] + dx, n[1] + dy, n[2] + dx, n[3] + dy] }
        };
    }
    "keep"
}
fn on_release(x, y) {
    if this.from == () { return false; }
    let was = this.from; this.from = ();
    if this.part == "new" {
        if this.moved {
            if this.draft == () { this.say_full(); }
            else if net_long(this.draft) > 0.5 { this.nets.push(upright(tidy(long_enough(this.draft)))); sound("net"); this.changed_nets(); }
        }
    } else if this.moved { this.nets[this.hold] = upright(tidy(long_enough(this.draft))); sound("net"); this.changed_nets(); }
    else { this.nets.remove(this.hold); this.hits = []; sound("off"); this.changed_nets(); }
    this.draft = (); this.hold = -1; this.moved = false;
    "keep"
}
fn say_full() { this.why = "Tap a trampoline to take it away first"; this.full = this.time; sound("off"); }

// With keys, a net in hand that's moved, turned, and put up
fn hand() { let c = this.cursor; let long = [1.4, 2.1, 3.0][c[3]] / 2.0; let a = c[2] * 0.0174533; [c[0] - cos(a) * long, c[1] + sin(a) * long, c[0] + cos(a) * long, c[1] - sin(a) * long] }
fn move_cursor(step) {
    let dx = 0.0; let dy = 0.0;
    if held("ArrowLeft") || held("a") { dx -= 1.0; } if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dy += 1.0; } if held("ArrowDown") || held("s") { dy -= 1.0; }
    this.rush = if dx == 0.0 && dy == 0.0 { 0.0 } else { min((this.rush ?? 0.0) + step * 9.0, 6.0) };
    let v = (1.5 + this.rush) * step;
    this.cursor[0] = limit(this.cursor[0] + dx * v, 0.8, 9.2); this.cursor[1] = limit(this.cursor[1] + dy * v, 2.0, 9.0);
    if held("q") { this.cursor[2] -= 60.0 * step; } if held("e") { this.cursor[2] += 60.0 * step; }
    this.cursor[2] = limit(this.cursor[2], -80.0, 80.0);
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen == "end" { return this.trek_key(key); }
    if this.trek.screen != "play" { return false; }
    if is_steering(key) || key == "q" || key == "e" { this.keys = true; this.clue = (); return true; }
    switch key {
        " " => { this.press_drop(); return true; }
        "l" => { this.keys = true; this.cursor[3] = (this.cursor[3] + 1) % 3; return true; }
        "Enter" => {
            if !this.keys { this.keys = true; return true; }
            if this.nets.len() >= this.night.nets { this.say_full(); return true; }
            if this.phase == "fly" && this.coming_home() { return true; }
            this.nets.push(upright(tidy(this.hand()))); sound("net"); this.changed_nets(); return true;
        }
        "Backspace" => {
            if this.nets.len() == 0 || (this.phase == "fly" && this.coming_home()) { return true; }
            let k = 0; let c = this.cursor;
            for i in 1..this.nets.len() { let n = this.nets[i]; let m = this.nets[k]; if distance((n[0] + n[2]) / 2.0, (n[1] + n[3]) / 2.0, c[0], c[1]) < distance((m[0] + m[2]) / 2.0, (m[1] + m[3]) / 2.0, c[0], c[1]) { k = i; } }
            this.nets.remove(k); this.hits = []; sound("off"); this.changed_nets(); return true;
        }
        "h" => { this.show_clue(); return true; }
        "m" => { if this.phase != "fly" || !this.coming_home() { this.open_trek(); } return true; }
        _ => {}
    }
    false
}
fn press_drop() { if this.phase == "plan" { this.drop(); } else if this.phase == "fly" && !this.coming_home() { this.missed(""); } }
// Whether everybody in the air is on the way to their own bed, which no button should stop
fn coming_home() {
    for i in 0..this.fly.len() {
        if this.fly[i].held != () { continue; }
        let r = roll_ahead(this.fly[i], "dream", this.time, 14, 0.05);
        if r.touch != "bed" || r.thing != i { return false; }
        for p in r.points { if p[1] < 1.3 { return false; } }
    }
    true
}

// The bulb points out one net of a way that works, the first that isn't there yet
fn show_clue() {
    if this.phase == "asleep" { return; }
    sound("idea"); this.keys = false;
    for n in this.night.answer {
        let there = false;
        for m in this.nets { if distance(m[0], m[1], n[0], n[1]) < 0.45 && distance(m[2], m[3], n[2], n[3]) < 0.45 { there = true; } }
        if !there { this.clue = n; return; }
    }
    this.clue = [];
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Open the map" }, #{ id: "bulb", x: 0.85, y: 0.03, w: 0.12, h: 0.1, label: "Show where a trampoline could go" }];
    if this.phase == "plan" || this.phase == "fly" { all.push(#{ id: "drop", x: 0.29, y: 1.365, w: 0.42, h: 0.115, label: if this.phase == "plan" { "Drop the goo" } else { "Back to the perch" } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen == "play" {
        if id == "bulb" { this.show_clue(); return "keep"; }
        if id == "map" && this.phase == "fly" && this.coming_home() { return true; }
        if id == "drop" { this.press_drop(); return "keep"; }
    }
    this.trek_spot(id)
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.screen != "end" { return ""; }
    let n = this.trek.level; let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    (if n == 0 { "Goo Bounce, " + date_of(this.trek.day).name } else { "Goo Bounce, " + this.trek_name() }) + "\n" + line + " in " + this.drops + if this.drops == 1 { " drop" } else { " drops" }
}

/* ---- Finding a way, for the level maker ---- */

// Where a goo goes in a night with some nets, from the moment it drops: #{ points, bed (whether it's its own), end }
fn trial(night, nets, i, t) {
    let v = random(1000000000);
    course("try", v, dream_of(night, nets));
    let g = night.goos[i]; let b = new_ball(g[0], g[1]); b.vx = g[2] * 1.0;
    let r = roll_ahead(b, "try", t, 14, 0.05);
    let pts = r.points; let end = pts.len();
    for k in 0..pts.len() { if pts[k][1] < 1.3 { end = k; break; } }
    #{ points: if end < pts.len() { pts.extract(0, end) } else { pts }, bed: r.touch == "bed" && r.thing == i && end == pts.len(), grump: r.touch == "grump" }
}
fn all_home(night, nets, t) { for i in 0..night.goos.len() { if !trial(night, nets, i, t).bed { return false; } } true }
// How many of some shaky tries still work
fn steady(night, nets, t, tries) {
    let ok = 0;
    for k in 0..tries {
        let off = []; for n in nets { let m = n; for j in 0..4 { m[j] += (random() - 0.5) * 0.16; } off.push(m); }
        if all_home(night, off, t + (random() - 0.5) * 0.24) { ok += 1; }
    }
    ok
}
fn net_from(at, angle, long) {
    // One that a goo at this place just touches, seen from above
    let a = angle * 0.0174533; let r = goo_size() / 2.0 + 0.13;
    let x = at[0] - sin(a) * r; let y = at[1] - cos(a) * r; let h = long / 2.0;
    [x - cos(a) * h, y + sin(a) * h, x + cos(a) * h, y - sin(a) * h]
}
fn is_free(night, n) {
    if min(n[0], n[2]) < 0.2 || max(n[0], n[2]) > 9.8 || min(n[1], n[3]) < 1.8 || max(n[1], n[3]) > net_top() { return false; }
    for k in 0..5 {
        let x = n[0] + (n[2] - n[0]) * k / 4.0; let y = n[1] + (n[3] - n[1]) * k / 4.0;
        for t in night.things { if t[0] == "wind" { continue; } if t[0] == "grump" { if distance(x, y, t[1], t[2]) < 0.9 { return false; } continue; } if t[0] == "mobile" { if distance(x, y, t[1], t[2]) < t[3] / 2.0 + 0.2 { return false; } continue; } let w = t[3] / 2.0 + 0.2; let h = t[4] / 2.0 + 0.2; let sx = 0.0; let sy = 0.0; if t[0] == "slide" { sx = t[5]; sy = t[6]; } if x > min(t[1], t[1] + sx) - w && x < max(t[1], t[1] + sx) + w && y > min(t[2], t[2] + sy) - h && y < max(t[2], t[2] + sy) + h { return false; } }
        for b in night.beds { if abs(x - b[0]) < 1.4 && y > b[1] - 0.8 && y < b[1] + 0.9 { return false; } }
        for g in night.goos { if distance(x, y, g[0], g[1]) < 0.9 { return false; } }
    }
    true
}
// Three lights along the way everybody takes
fn lights_on(night, nets, t) {
    let r = trial(night, nets, 0, t).points; if night.goos.len() > 1 { r += trial(night, nets, 1, t).points; }
    let n = r.len(); let all = [];
    for part in [0.3, 0.55, 0.8] { let p = r[(n * part).to_int()]; all.push([(p[0] * 10.0).round() / 10.0, (p[1] * 10.0).round() / 10.0]); }
    all
}

// A made night begins with a way through the air, made up a bounce at a time. What's in the way is put where that way isn't.
fn make(plan) {
    let page = switch plan.land { "nursery" => 0, "toys" => 1, "loft" => 2, _ => 3 };
    let count = plan.nets.round().to_int();
    let x = 1.4 + random() * 7.2;
    let night = #{ name: "", page: page, goos: [[(x * 10.0).round() / 10.0, 12.2, if random(3) == 0 { if x < 5.0 { 3.5 } else { -3.5 } } else { 0.0 }]], beds: [[50.0, 50.0]], nets: count, things: [], lights: [], answer: [], at: 0 };
    if page == 2 { night.things.push(if random(2) == 0 { ["wind", 2.0 + random() * 6.0, 7.5, 2.0, 9.0, 0.0, 12.0 + random(6)] } else { ["wind", 5.0, 5.0 + random() * 4.0, 9.0, 2.4, if random(2) == 0 { 7.0 } else { -7.0 }, 0.0] }); }
    let nets = [];
    for k in 0..count {
        let r = trial(night, nets, 0, 0.0);
        let least = if k == 0 { 10 } else { this_after(r.points, nets[k - 1]) + 14 };
        let found = false;
        for q in 0..12 {
            if least + 4 >= r.points.len() { break; }
            let i = least + random(min(r.points.len() - least, 26)); let p = r.points[i];
            if p[1] > r.points[i - 1][1] || p[1] < 2.2 || p[1] > 9.2 { continue; }
            let n = tidy(net_from(p, random(9) * 10 - 40, pick([1.4, 2.1, 2.1, 3.0])));
            if !is_free(night, n) { continue; }
            let more = nets; more.push(n);
            let q = trial(night, more, 0, 0.0);
            // (Straight into a wall is no fun)
            if q.points.len() < i + 22 { continue; }
            nets = more; found = true; break;
        }
        if !found { return; }
    }
    let r = trial(night, nets, 0, 0.0).points;
    let from = this_after(r, nets[count - 1]) + 12;
    if from + 3 >= r.len() { return; }
    let k = -1;
    for q in 0..14 { let i = from + random(r.len() - from); if r[i][1] < r[i - 1][1] - 0.08 && r[i][0] > 1.4 && r[i][0] < 8.6 && r[i][1] < 10.6 && r[i][1] > 3.2 { k = i; break; } }
    if k < 0 { return; }
    night.beds = [[(r[k][0] * 10.0).round() / 10.0, ((r[k][1] - 0.9) * 10.0).round() / 10.0]];
    for n in nets { let b = night.beds[0]; for q in [[n[0], n[1]], [n[2], n[3]], [(n[0] + n[2]) / 2.0, (n[1] + n[3]) / 2.0]] { if abs(q[0] - b[0]) < 1.7 && abs(q[1] - b[1]) < 1.6 { return; } } }
    let way = r.extract(0, k);
    // What's in the way, clear of the way itself
    let things = []; let want = 2 + random(3);
    for q in 0..40 {
        if things.len() >= want { break; }
        let t = if plan.grumps && random(3) == 0 { ["grump", 1.0 + random() * 8.0, 3.0 + random() * 8.0] } else if page == 1 && random(2) == 0 { ["slide", 2.0 + random() * 3.0, 3.5 + random() * 7.0, 1.8, 0.9, 2.0 + random() * 2.0, 0.0, 4, random(4) / 4.0] } else { ["pillow", 1.0 + random() * 8.0, 3.5 + random() * 7.0, 0.9 + random() * 2.6, 0.8 + random() * 2.0] };
        for j in 1..3 { t[j] = (t[j] * 10.0).round() / 10.0; }
        if t[0] == "pillow" { t[3] = (t[3] * 10.0).round() / 10.0; t[4] = (t[4] * 10.0).round() / 10.0; }
        if t[0] == "slide" { t[5] = (t[5] * 10.0).round() / 10.0; }
        let clear = true;
        for p in way { if in_reach(t, p[0], p[1], 0.95) { clear = false; break; } }
        for o in things { if clear && near_things(o, t) { clear = false; } }
        for n in nets { if clear && (in_reach(t, n[0], n[1], 0.5) || in_reach(t, n[2], n[3], 0.5)) { clear = false; } }
        let b = night.beds[0]; if clear && (in_reach(t, b[0], b[1], 1.5) || in_reach(t, b[0], b[1] + 1.2, 1.2)) { clear = false; }
        if clear { things.push(t); }
    }
    if things.len() < 2 { return; }
    for t in things { night.things.push(t); }
    // It has to need its nets, and to work for a hand that's a little off. (A try noted in game.json does)
    if !plan.known && (trial(night, [], 0, 0.0).bed || !all_home(night, nets, 0.0) || steady(night, nets, 0.0, 6) < 4) { return; }
    night.answer = nets; night.lights = lights_on(night, nets, 0.0);
    night
}
// The first point of a way that's right at a net
fn this_after(points, n) {
    let x = (n[0] + n[2]) / 2.0; let y = (n[1] + n[3]) / 2.0; let best = 0; let near = 99.0;
    for i in 0..points.len() { let d = distance(points[i][0], points[i][1], x, y); if d < near { near = d; best = i; } }
    best
}
fn in_reach(t, x, y, much) {
    if t[0] == "grump" { return distance(x, y, t[1], t[2]) < 0.55 + much; }
    let more = if t[0] == "slide" { t[5] } else { 0.0 };
    x > t[1] - t[3] / 2.0 - much && x < t[1] + more + t[3] / 2.0 + much && y > t[2] - t[4] / 2.0 - much && y < t[2] + t[4] / 2.0 + much
}
fn near_things(a, b) { let w = if b[0] == "grump" { 0.6 } else { b[3] / 2.0 }; let more = if b[0] == "slide" { b[5] } else { 0.0 }; for x in [b[1] - w, b[1], b[1] + w + more, b[1] + more / 2.0] { let h = if b[0] == "grump" { 0.6 } else { b[4] / 2.0 }; for y in [b[2] - h, b[2], b[2] + h] { if in_reach(a, x, y, 0.3) { return true; } } } false }

/* ---- Drawing ---- */

fn set_camera() { camera(5.0, 7.75, 36.0, 5.0, 7.15, 0.0, 16.9); }
fn splash(x, y, color, n) { set_camera(); let at = on_screen(x, y, 0.0); if at != () { burst(at.x, at.y, color, n); } }
fn page_now() { this.night.page ?? if this.trek.level == 0 { 0 } else { trek_page(this.trek.level) } }

fn draw() {
    set_camera();
    if this.on_map() { this.draw_room(this.trek.page); if this.talking() { this.draw_talk(); } else { this.draw_trek(); } return; }
    this.lay_out();
    this.draw_room(this.page_now());
    this.draw_things();
    this.draw_beds();
    this.draw_nets();
    this.draw_goos();
    if this.trek.screen == "end" {
        let n = this.trek.level;
        this.draw_trek_end(#{ title: ["Sound asleep", "Sleep tight!", "Sweet dreams!"][this.won - 1], good: true, stars: this.won, goo: "hero", mood: "asleep", says: "" + this.lights_lit() + " of 3 lights, " + this.drops + (if this.drops == 1 { " drop" } else { " drops" }) + " (" + this.most_drops() + " for a star)" });
        this.draw_talk();
        return;
    }
    if !this.talking() { this.draw_top(); }
    this.draw_talk();
}

fn draw_top() {
    for s in this.spots() {
        if s.id == "map" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); for i in 0..3 { rect(s.x + 0.03, s.y + 0.026 + i * 0.019, 0.06, 0.01, 0.005, paint("light")); } }
        if s.id == "bulb" { rect(s.x, s.y, s.w, s.h, 0.035, paint("shade")); glow(s.x + 0.02, s.y + 0.008, 0.08, 0.08, 0.03, fade("star", 0.4)); oval(s.x + 0.035, s.y + 0.014, 0.05, 0.05, "star"); rect(s.x + 0.046, s.y + 0.062, 0.028, 0.02, 0.006, "#c9d3ea"); }
        if s.id == "drop" { draw_button(s, if this.phase == "plan" { "Drop" } else { "Back" }, if this.phase == "plan" { "button" } else { "#6a6f9a" }, true); }
    }
    badge(this.trek_name(), 0.17, 0.037, 0.24);
    badge("star", "star", "" + this.lights_lit() + "/3", 0.425, 0.037, 0.17);
    badge("drop", "hero", "" + this.drops + "/" + this.most_drops(), 0.61, 0.037, 0.22);
    // The trampolines there are, and those still to use
    let left = this.night.nets - this.nets.len();
    for i in 0..this.night.nets { let x = 0.045 + i * 0.058; rect(x, 1.42, 0.046, 0.014, 0.007, if i < left { "net" } else { "#ffffff40" }); for k in [0.0, 0.034] { plain_oval(x + k, 1.413, 0.013, 0.027, if i < left { "light" } else { "#ffffff40" }); } }
    if left > 0 { text_left("" + left + " left", 0.045, 1.46, 0.034, "light"); }
    if this.phase == "back" && this.why != "" { hint(this.why, 0.2); }
    else if this.full != () && this.time - this.full < 1.8 && this.time >= this.full { hint(this.why, 1.3); }
    else if this.clue == [] { hint("All in place. Watch the moment to drop", 1.3); }
    else if this.trek.level == 1 && this.phase == "plan" { hint(if this.nets.len() == 0 { "Draw a line under the goo" } else if this.drops == 0 { "Now let it drop" } else { "Drag an end to tilt it" }, 1.3); }
}

fn goo_look(i) { if i == 0 { #{ color: "hero", eyes: "round", cap: "beanie", cloth: "#4f8dff" } } else { #{ color: "second", eyes: "one", cap: "wizard_hat", cloth: "#ff9a5a" } } }

fn draw_goos() {
    for i in 0..this.fly.len() {
        let b = this.fly[i]; let look = goo_look(i); let g = this.night.goos[i];
        let size = goo_size();
        let done = b.held != () && b.touch == "bed" || this.phase == "asleep" || this.trek.screen == "end";
        // Its perch: a drawer in the air on two ribbons
        solid_block(#{ x: g[0], y: g[1] - 0.62, z: 0.0, w: 1.25, h: 0.2, d: 1.3, round: 0.09, color: look.cloth });
        for s in [-1, 1] { solid_can(#{ x: g[0] + s * 0.5, y: g[1] + 1.4, z: -0.3, w: 0.05, h: 4.0, color: "#ffffff" }); }
        let mood = if done { "asleep" } else if this.phase == "plan" { "sleepy" } else if this.phase == "back" { "dizzy" } else if b.vy > 2.0 { "joy" } else { "surprised" };
        let x = b.x; let y = b.y;
        if done { let bed = this.night.beds[i]; x = bed[0] - 0.12; y = bed[1] + 0.36 + size / 2.0 + wave(0.5, i) * 0.02; }
        else if this.phase == "back" { let t = limit(1.0 - this.wait / 0.75, 0.0, 1.0); t = t * t * (3.0 - 2.0 * t); x += (g[0] - x) * t; y += (g[1] - y) * t; solid_ball(#{ x: x, y: y + 0.05, z: 0.1, size: 1.5, color: "#bfe8ff44" }); }
        solid_goo(#{ name: "goo" + i, x: x, y: y - size / 2.0, z: 0.2, size: size, color: look.color, eyes: look.eyes, mood: mood, foot: if this.phase == "fly" && !done { 0 } else { 1 }, wears: [look.cap], roll: if this.phase == "fly" && !done { limit(b.vx * 4.0, -40.0, 40.0) } else { 0.0 } });
        if done { let at = on_screen(x + 0.6, y + 0.9, 0.0); for k in 0..3 { let f = (this.time * 0.4 + k / 3.0 + i * 0.2) % 1.0; text("z", at.x + f * 0.05 + sin(f * 7.0) * 0.012, at.y - f * 0.12, 0.03 + f * 0.03, fade("light", 1.0 - f)); } }
    }
    // Where it went the last time
    if this.phase == "plan" || this.phase == "back" {
        for i in 0..this.trace.len() { let c = goo_look(i).cloth; for p in this.trace[i] { let at = on_screen(p[0], p[1], 0.0); plain_oval(at.x - 0.008, at.y - 0.008, 0.016, 0.016, fade(c, 0.75)); } }
    }
}

fn draw_nets() {
    for i in 0..this.nets.len() {
        if i == this.hold && this.draft != () { continue; }
        let sag = 0.0; for h in this.hits { if h[0] == i { sag = sin(h[1] * 26.0) * exp(-h[1] * 6.0) * 0.5; } }
        draw_net(this.nets[i], sag, 1.0);
    }
    if this.draft != () && (this.moved || this.hold >= 0) { draw_net(this.draft, 0.0, 0.8); this.draw_bounce(this.draft); }
    if this.keys && this.phase != "asleep" { draw_net(this.hand(), 0.0, 0.5 + wave(1.5, 0.0) * 0.12); this.draw_bounce(this.hand()); }
    if this.clue != () && this.clue != [] { draw_net(this.clue, 0.0, 0.45 + wave(1.5, 0.0) * 0.2); let at = on_screen((this.clue[0] + this.clue[2]) / 2.0, (this.clue[1] + this.clue[3]) / 2.0, 0.6); ring(at.x - 0.09, at.y - 0.09, 0.18, 0.18, 0.008, fade("star", 0.8)); }
}
// A band between two knobs, whose color and knobs say how hard it bounces
fn draw_net(n, sag, shown) {
    let kind = net_kind(n); let color = ["net3", "net2", "net"][kind];
    let long = net_long(n); let a = atan(n[2] - n[0], n[3] - n[1]) * 57.2958 - 90.0; let r = a * 0.0174533;
    let c = if shown < 1.0 { fade(color, shown) } else { color };
    let parts = if abs(sag) > 0.02 { 6 } else { 1 };
    for k in 0..parts {
        let t0 = k * 1.0 / parts - 0.5; let t1 = (k + 1.0) / parts - 0.5;
        let s0 = -sag * cos(t0 * 3.1416); let s1 = -sag * cos(t1 * 3.1416); let m = (t0 + t1) / 2.0 * long; let s = (s0 + s1) / 2.0;
        solid_block(#{ x: (n[0] + n[2]) / 2.0 + cos(r) * m + sin(r) * s, y: (n[1] + n[3]) / 2.0 - sin(r) * m + cos(r) * s, z: 0.0, w: long / parts + 0.03, h: 0.2, d: 1.5, round: 0.08, roll: a - atan(long / parts, s1 - s0) * 57.2958 + 90.0, color: c });
    }
    for e in [[n[0], n[1]], [n[2], n[3]]] {
        solid_can(#{ x: e[0], y: e[1], z: 0.0, w: 0.34, h: 1.8, tilt: 90, round: 0.1, color: if shown < 1.0 { fade("#ffffff", shown) } else { "#ffffff" } });
        solid_can(#{ x: e[0], y: e[1], z: 0.95, w: 0.2, h: 0.1, tilt: 90, sides: 6, color: c });
    }
}
// Which way a net that's being drawn sends a goo, and how far
fn draw_bounce(n) {
    let u = upright(n); let long = net_long(u); if long < 0.5 { return; }
    let r = atan(u[2] - u[0], u[3] - u[1]) - 1.5708; let v = [12.6, 10.6, 8.6][net_kind(u)];
    let x = (u[0] + u[2]) / 2.0 + sin(r) * 0.6; let y = (u[1] + u[3]) / 2.0 + cos(r) * 0.6;
    for k in 1..8 { let t = k * 0.09; let at = on_screen(x + sin(r) * v * t, y + cos(r) * v * t - 7.0 * t * t, 0.0); let s = 0.024 - k * 0.0018; plain_oval(at.x - s / 2.0, at.y - s / 2.0, s, s, fade("light", 0.85)); }
}

fn draw_beds() {
    for i in 0..this.night.beds.len() {
        let b = this.night.beds[i]; let look = goo_look(i); let name = "bed " + i;
        let full = this.fly.len() > i && this.fly[i].touch == "bed" || this.phase == "asleep" || this.trek.screen == "end";
        if model(name) {
            solid_block(#{ y: -0.28, w: 2.3, h: 0.3, d: 1.7, round: 0.1, color: "#6f74d8" });
            solid_block(#{ x: -1.12, y: 0.12, w: 0.18, h: 1.3, d: 1.7, round: 0.09, color: "#8a8ff0" }); solid_block(#{ x: 1.12, y: -0.1, w: 0.18, h: 0.8, d: 1.7, round: 0.09, color: "#8a8ff0" });
            for s in [-1, 1] { solid_ball(#{ x: -1.12, y: 0.82, z: s * 0.7, size: 0.26, color: "star" }); solid_ball(#{ x: 1.12, y: 0.34, z: s * 0.7, size: 0.22, color: "star" }); solid_can(#{ x: s * 0.95, y: -0.6, z: 0.6, w: 0.2, h: 0.4, color: "#565bb8" }); }
            // (It rests on a small cloud, since it hangs in the air)
            for q in [[-0.95, -0.9, 0.85], [-0.4, -1.0, 1.05], [0.25, -0.98, 1.1], [0.9, -0.88, 0.8]] { solid_ball(#{ x: q[0], y: q[1], z: 0.0, w: q[2], h: q[2] * 0.5, d: 1.5, color: "#e4e8ff" }); }
            solid_block(#{ y: 0.08, w: 2.0, h: 0.42, d: 1.55, round: 0.16, color: "#ffffff" });
            solid_ball(#{ x: -0.68, y: 0.42, w: 0.72, h: 0.34, d: 1.2, color: "#eef0ff" });
            end_model();
        }
        solid_model(name, #{ x: b[0], y: b[1], z: 0.0 });
        // The blanket has its goo's color, with stars for one and stripes for the other
        let up = if full { 0.52 } else { 0.32 };
        solid_block(#{ x: b[0] + 0.38, y: b[1] + up - 0.1, z: if full { 0.42 } else { 0.0 }, w: 1.34, h: if full { 0.52 } else { 0.2 }, d: if full { 0.9 } else { 1.64 }, round: 0.1, color: look.cloth });
        for k in 0..3 { let x = b[0] - 0.06 + k * 0.44; if i == 0 { solid_star(#{ x: x, y: b[1] + 0.08, z: 0.9, size: 0.26, d: 0.08, color: "#ffffff" }); } else { solid_block(#{ x: x, y: b[1] + 0.06, z: 0.84, w: 0.12, h: 0.34, d: 0.08, round: 0.03, color: "#ffffff" }); } }
        if !full { let at = on_screen(b[0], b[1] + 1.2, 0.0); let bob = wave(1.4, i) * 0.008; sign("arrow", at.x - 0.025, at.y - 0.03 + bob, 0.05, 0.05, fade(look.cloth, 0.9), 90); }
    }
    for k in 0..3 {
        if this.night.lights.len() <= k { break; }
        let l = this.night.lights[k]; let lit = this.lit[k]; let bob = wave(1.1, k * 2.0) * 0.07;
        if lit { solid_ball(#{ x: l[0], y: l[1] + bob, z: -0.9, size: 0.2, color: "#fff2c0", look: "glow" }); continue; }
        solid_star(#{ x: l[0], y: l[1] + bob, z: 0.0, size: 0.72, d: 0.26, roll: wave(0.8, k) * 16.0, color: "star", look: "glow" });
    }
}

fn draw_things() {
    let page = this.page_now(); let n = 0;
    let at = #{}; let first = this.night.beds.len() * 2 + this.nets.len();
    for c in course_now("dream", this.time) { at["" + c.thing] = c; }
    let thing = first;
    for t in this.night.things {
        n += 1;
        switch t[0] {
            "pillow" => { draw_pillow(t[1], t[2], t[3], t[4], page, n); thing += 1; }
            "slide" => {
                let c = at["" + thing]; thing += 1;
                let up = t[6] != 0;
                // Its rail, and a toy train or a lift on it
                if up { for s in [-1, 1] { solid_can(#{ x: t[1] + s * 0.3, y: t[2] + t[6] / 2.0, z: -0.9, w: 0.12, h: t[6] + t[4], color: "rail" }); } }
                else { let y = t[2] - t[4] / 2.0 - 0.1; solid_block(#{ x: t[1] + t[5] / 2.0, y: y, z: 0.0, w: abs(t[5]) + t[3] + 0.3, h: 0.1, d: 1.3, round: 0.04, color: "rail" }); for k in 0..(abs(t[5]) + t[3]).to_int() + 1 { solid_block(#{ x: min(t[1], t[1] + t[5]) - t[3] / 2.0 + 0.1 + k, y: y - 0.1, z: 0.0, w: 0.22, h: 0.12, d: 1.6, round: 0.04, color: "#6a70c0" }); } }
                draw_train(c.x, c.y, t[3], t[4], up, n, this.time);
            }
            "mobile" => {
                let c = at["" + thing]; thing += 1; let r = c.roll * 0.0174533;
                solid_can(#{ x: t[1], y: t[2] + 6.0, z: -0.5, w: 0.05, h: 12.0, color: "#ffffff" });
                solid_block(#{ x: c.x, y: c.y, z: 0.0, w: t[3], h: 0.34, d: 0.9, round: 0.16, roll: c.roll, color: "#ffb0d0" });
                solid_ball(#{ x: c.x, y: c.y, z: 0.4, size: 0.7, color: "star" });
                for s in [-1, 1] { let x = c.x + cos(r) * s * (t[3] / 2.0 - 0.1); let y = c.y - sin(r) * s * (t[3] / 2.0 - 0.1); if s < 0 { solid_star(#{ x: x, y: y, z: 0.45, size: 0.62, d: 0.24, color: "star" }); } else { solid_ball(#{ x: x, y: y, z: 0.35, size: 0.52, color: "#8fd8ff" }); } }
            }
            "grump" => { thing += 1; solid_goo(#{ name: "grump" + n, x: t[1], y: t[2] - 0.52 + wave(0.8, n) * 0.05, z: 0.0, size: 1.12, color: "grump", eyes: "slits", mood: if this.phase == "asleep" || this.trek.screen == "end" { "asleep" } else { "angry" }, foot: 0, wears: ["horns"], marks: "dipped", mark: "#3a1850" }); for k in 0..3 { let a = k * 2.1 + this.time * 0.7; solid_ball(#{ x: t[1] + sin(a) * 0.72, y: t[2] + cos(a) * 0.55, z: -0.3, size: 0.36, color: "#6a4a9a55" }); } }
            "wind" => {
                let up = abs(t[6]) > abs(t[5]); let long = if up { t[4] } else { t[3] }; let wide = if up { t[3] } else { t[4] };
                for k in 0..9 {
                    let far = (luck(k * 5 + 3) * long + this.time * (3.0 + luck(k) * 2.0)) % long; let off = (luck(k * 9 + 1) - 0.5) * wide * 0.85;
                    let show = min(min(far, long - far) / long * 1.8, 0.55);
                    if up { solid_ball(#{ x: t[1] + off, y: t[2] - long / 2.0 + far, z: -0.6, w: 0.08, h: 1.4, d: 0.08, color: fade("#ffffff", show) }); }
                    else { let way = if t[5] < 0.0 { -1.0 } else { 1.0 }; solid_ball(#{ x: t[1] + way * (far - long / 2.0), y: t[2] + off, z: -0.6, w: 1.4, h: 0.08, d: 0.08, color: fade("#ffffff", show) }); }
                }
            }
            _ => {}
        }
    }
}
// Pillows in the bedroom, blocks among the toys, and clouds up in the loft
fn draw_pillow(x, y, w, h, page, n) {
    switch page {
        0 | 3 => {
            let color = ["#b7a6ff", "#ff9ec4", "#8fd0ff", "#ffc98f"][n % 4];
            // Stuffed fat, with a cord around its edge, a tassel at each corner, and buttons sewn in deep
            let deep = mix(color, "ink", 0.25); let edge = min(min(w, h) * 0.45, 0.42); let across = w > h; let many = max((max(w, h) / 1.1).to_int(), 1); let step = max(w, h) / many;
            solid_block(#{ x: x, y: y, z: 0.0, w: w * 0.97, h: h * 0.97, d: 1.9, round: edge, color: color }); solid_block(#{ x: x, y: y, z: 0.55, w: w + 0.04, h: h + 0.04, d: 0.14, round: 0.07, color: "#fff4fa" });
            for k in 0..many { let o = (k + 0.5) * step - max(w, h) / 2.0; let bx = if across { x + o } else { x }; let by = if across { y } else { y + o }; let s = min(w, h) * 0.5;
                solid_ball(#{ x: bx, y: by, z: 0.72, w: if across { step * 1.02 } else { w * 0.9 }, h: if across { h * 0.9 } else { step * 1.02 }, d: 0.72, color: mix(color, "light", 0.12) });
                solid_can(#{ x: bx, y: by, z: 1.07, w: s * 0.62, h: 0.05, tilt: 90, color: deep }); solid_ball(#{ x: bx, y: by, z: 1.09, w: s * 0.42, h: s * 0.42, d: 0.12, color: "star" }); }
            for a in [-1, 1] { for b in [-1, 1] { let r = 45 * a * b; let tx = x + a * w / 2.0; let ty = y + b * h / 2.0; solid_ball(#{ x: tx, y: ty, z: 0.6, size: 0.17, color: "star" }); solid_can(#{ x: tx + a * 0.11, y: ty + b * 0.11, z: 0.6, w: 0.2, h: 0.24, top: 0.4, roll: if b > 0 { r + 180 } else { r }, color: "#fff4fa" }); } }
        }
        1 => {
            // Toy blocks, side by side or in a stack
            let across = w >= h; let long = if across { w } else { h }; let many = max((long / 1.0).round().to_int(), 1); let step = long / many;
            for k in 0..many { let c = ["#ff7a7a", "#5fc8ff", "#ffd050", "#7fe09a", "#c08fff"][(k + n) % 5]; let o = -long / 2.0 + step * (k + 0.5); let bx = if across { x + o } else { x }; let by = if across { y } else { y + o };
                solid_block(#{ x: bx, y: by, z: 0.0, w: if across { step - 0.03 } else { w }, h: if across { h } else { step - 0.03 }, d: 1.7, round: 0.1, color: c });
                if (k + n) % 2 == 0 { solid_star(#{ x: bx, y: by, z: 0.88, size: min(min(w, h), step) * 0.6, d: 0.08, color: "#ffffff" }); } else { solid_ball(#{ x: bx, y: by, z: 0.86, w: min(min(w, h), step) * 0.5, h: min(min(w, h), step) * 0.5, d: 0.1, color: "#ffffff" }); }
            }
        }
        _ => {
            // One soft cloud: puffs of many sizes around its edge that melt together
            let name = "cloud " + w + " " + h + " " + n % 3;
            if new_shape(name, 1) {
                let thin = min(w, h); let parts = [#{ form: "block", y: h * 0.5, w: w * 0.8, h: h * 0.8, d: 1.3, round: thin * 0.38, color: "#eef1ff" }];
                let long = max(w, h); let many = limit((long / (thin * 0.36)).to_int(), 4, 13);
                for k in 0..many {
                    let s = thin * (0.62 + luck(k * 3 + n) * 0.26); let o = ((k + 0.5) / many - 0.5) * (long - s * 0.5); let off = (if k % 2 == 0 { 0.5 } else { -0.5 }) * (thin - s) * 1.15; let across = w >= h;
                    parts.push(#{ x: if across { o } else { off }, y: h * 0.5 + if across { off } else { o }, z: 0.2 + luck(k + n) * 0.3, w: s, h: s, d: s * 1.2, soft: thin * 0.07, color: if k % 3 == 0 { "#e3e8ff" } else { "#fbfcff" } });
                }
                shape(name, 1, #{ parts: parts });
            }
            solid_shape(name, #{ x: x, y: y - h / 2.0, z: 0.0 });
        }
    }
}
fn draw_train(x, y, w, h, up, n, time) {
    let color = ["#ff7a7a", "#5fc8ff", "#ffd050"][n % 3];
    solid_block(#{ x: x, y: y, z: 0.0, w: w, h: h, d: 1.3, round: 0.16, color: color });
    if up { for s in [-1, 1] { solid_block(#{ x: x, y: y + s * h * 0.3, z: 0.68, w: w * 0.7, h: 0.16, d: 0.08, color: "#ffffff" }); } solid_star(#{ x: x, y: y, z: 0.7, size: w * 0.6, d: 0.08, color: "star" }); return; }
    for k in 0..2 { solid_can(#{ x: x + (k - 0.5) * w * 0.55, y: y - h / 2.0 + 0.1, z: 0.66, w: 0.44, h: 0.14, tilt: 90, color: "#3a3f78" }); solid_can(#{ x: x + (k - 0.5) * w * 0.55, y: y - h / 2.0 + 0.1, z: 0.74, w: 0.18, h: 0.08, tilt: 90, color: "#ffffff" }); }
    for k in 0..2 { solid_block(#{ x: x + (k - 0.5) * w * 0.46, y: y + 0.12, z: 0.66, w: w * 0.3, h: h * 0.4, d: 0.06, round: 0.03, color: "#fff2b8", look: "glow" }); }
}

/* ---- The rooms ---- */

fn draw_room(page) {
    let top = ["#1a1f56", "#2a2266", "#10214f", "#0f1440"][page]; let low = ["#3a3f8f", "#5a3f9a", "#4a5fb0", "#3a3a8a"][page];
    sky(top, low); sunlight(-0.35, 0.7, 0.75, 0.85);
    let name = "room " + page;
    if model(name) { build_room(page); end_model(); }
    solid_model(name, #{ x: 0.0, y: 0.0, z: 0.0 });
    // Lamps on a string that swing a little, and what lives in each room
    if page < 2 {
        for i in 0..11 { let x = -2.0 + i * 1.4; let hang = 13.6 - sin((i % 5) * 0.785) * 0.8 + wave(0.7, i * 0.6) * 0.04; solid_ball(#{ x: x, y: hang, z: -1.8, w: 0.26, h: 0.34, d: 0.26, color: ["#ffd86a", "#ff9ec4", "#8fd8ff", "#a8f0b8"][i % 4], look: "glow" }); }
        solid_ball(#{ x: if page == 0 { 7.0 } else { 2.6 }, y: 9.6, z: -8.0, size: 1.9, color: "#fff4cf", look: "glow" });
        let mx = if page == 0 { 7.0 } else { 2.6 }; for q in [[-0.35, 0.3, 0.42], [0.35, -0.15, 0.3], [-0.1, -0.5, 0.26], [0.42, 0.42, 0.2]] { solid_can(#{ x: mx + q[0], y: 9.6 + q[1], z: -7.0, w: q[2], h: 0.05, tilt: 90, color: "#d2bc8c", look: "glow" }); }
    } else {
        solid_ball(#{ x: 7.4, y: 11.4, z: -14.0, size: if page == 3 { 6.0 } else { 3.4 }, color: "#fff4cf", look: "glow" });
        for i in 0..4 { let x = -7.0 + (i * 6.1 + this.time * (0.22 + i * 0.05)) % 24.0; let y = 3.0 + i * 3.2; for k in 0..3 { solid_ball(#{ x: x + (k - 1) * 1.3, y: y + (k % 2) * 0.4, z: -9.0 - i, w: 2.3 - abs(k - 1) * 0.6, h: 1.1, d: 1.0, color: "#aab4ec" }); } }
    }
    for i in 0..14 { let tw = 0.5 + wave(0.6 + luck(i) * 0.8, i * 1.7) * 0.5; let at = on_screen(luck(i * 3) * 14.0 - 2.0, 5.0 + luck(i * 7 + 2) * 10.0, -12.0); if page > 1 { plain_oval(at.x, at.y, 0.007, 0.007, fade("#ffffff", tw * 0.8)); } }
    let asleep = this.trek.screen == "end" || this.phase == "asleep";
    let who = [["#8fe0b0", "sprout"], ["#ffb0d0", "bunny_ears"], ["#a8d8ff", "wings"], ["#c8a8ff", "antennae"]][page];
    let x = [8.9, 1.2, 8.8, 1.3][page];
    solid_goo(#{ name: "nurse", x: x, y: 1.05, z: 0.8, size: 1.15, color: "#9a8bff", mood: if asleep { "joy" } else { "sleepy" }, wears: ["glasses"], turn: if x > 5.0 { -18 } else { 18 } });
    solid_goo(#{ name: "friend" + page, x: 10.0 - x, y: 1.05, z: 0.4, size: 0.85, color: who[0], mood: "asleep", wears: [who[1]] });
}
fn build_room(page) {
    if page < 2 {
        let wall = ["#4a4fa8", "#6a4fae"][page]; let left = [4.9, 0.6][page]; let back = -3.0;
        // The wall around a window
        for b in [[(left - 25.0) / 2.0, 7.5, left + 25.0, 30.0], [(left + 4.2 + 35.0) / 2.0, 7.5, 35.0 - left - 4.2, 30.0], [left + 2.1, 0.0, 4.2, 14.4], [left + 2.1, 17.6, 4.2, 11.6]] { solid_block(#{ x: b[0], y: b[1], z: back, w: b[2], h: b[3], d: 0.6, color: wall }); }
        for k in 0..130 { let x = -20.0 + (k % 26) * 2.0 + (k / 26 % 2) * 1.0; let y = 2.6 + (k / 26) * 2.6; if x > left - 0.5 && x < left + 4.7 && y > 6.6 && y < 12.4 { continue; } solid_star(#{ x: x, y: y, z: back + 0.32, size: 0.3, d: 0.06, color: mix(wall, "#ffffff", 0.22) }); }
        for x in [left, left + 4.2] { solid_block(#{ x: x, y: 9.5, z: back + 0.3, w: 0.32, h: 5.0, d: 0.5, round: 0.1, color: "#c8ccff" }); }
        for y in [7.1, 11.9] { solid_block(#{ x: left + 2.1, y: y, z: back + 0.34, w: 4.9, h: 0.34, d: 0.7, round: 0.1, color: "#c8ccff" }); }
        solid_block(#{ x: left + 2.1, y: 9.5, z: back, w: 0.16, h: 4.6, d: 0.2, color: "#c8ccff" }); solid_block(#{ x: left + 2.1, y: 9.5, z: back, w: 4.2, h: 0.16, d: 0.2, color: "#c8ccff" });
        // Hills outside, curtains to each side, and a paneled foot to the wall
        for q in [[0.4, 6.0, 3.6], [2.6, 5.7, 4.4], [4.4, 6.1, 3.2]] { solid_ball(#{ x: left + q[0], y: q[1], z: -6.4, w: q[2] * 1.3, h: q[2], d: 1.0, color: "#26306e" }); }
        solid_can(#{ x: left + 2.1, y: 12.5, z: back + 0.8, w: 0.16, h: 6.4, roll: 90, color: "#ffd86a" }); for s in [-1, 1] { solid_ball(#{ x: left + 2.1 + s * 3.25, y: 12.5, z: back + 0.8, size: 0.36, color: "#ffd86a" }); for k in 0..3 { solid_can(#{ x: left + 2.1 + s * (2.4 + k * 0.3), y: 9.6, z: back + 0.75, w: 0.4, h: 5.7, top: 0.8, round: 0.12, color: ["#5a62c8", "#8a5fc8"][page] }); } solid_block(#{ x: left + 2.1 + s * 2.7, y: 8.6, z: back + 0.95, w: 1.0, h: 0.2, d: 0.3, round: 0.08, color: "#ffd86a" }); }
        for k in 0..38 { solid_block(#{ x: -21.2 + k * 1.42, y: 2.0, z: back + 0.32, w: 1.2, h: 1.5, d: 0.12, round: 0.05, color: mix(wall, "#c8ccff", 0.12) }); } solid_block(#{ x: 5.0, y: 2.95, z: back + 0.4, w: 60.0, h: 0.18, d: 0.3, round: 0.06, color: mix(wall, "#c8ccff", 0.4) });
        solid_block(#{ x: 5.0, y: 13.9, z: -2.0, w: 60.0, h: 0.06, d: 0.06, color: "#2a2f6a" });
        solid_block(#{ x: 5.0, y: 0.2, z: 0.0, w: 60.0, h: 1.7, d: 6.0, round: 0.05, color: ["#383c8c", "#523a90"][page] });
        solid_block(#{ x: 5.0, y: 1.06, z: 0.4, w: 8.4, h: 0.12, d: 2.8, round: 0.06, color: ["#ff9ec4", "#5fc8ff"][page] }); solid_block(#{ x: 5.0, y: 1.1, z: 0.4, w: 7.6, h: 0.1, d: 2.3, round: 0.05, color: ["#ffd0e2", "#a8e2ff"][page] }); for k in 0..21 { for s in [-1, 1] { solid_can(#{ x: 5.0 + s * 4.3, y: 1.06, z: -0.9 + k * 0.13, w: 0.05, h: 0.4, roll: 90, color: "#fff4fa" }); } } for k in 0..7 { solid_star(#{ x: 2.0 + k, y: 1.16, z: 0.6, size: 0.5, d: 0.03, tilt: -90, color: ["#ff9ec4", "#5fc8ff"][page] }); }
        // Something on the wall: shelves with books and toys
        let sx = [1.9, 7.6][page];
        for y in [4.2, 8.4] {
            solid_block(#{ x: sx, y: y, z: back + 0.7, w: 3.4, h: 0.18, d: 0.9, round: 0.06, color: mix("#c8ccff", wall, 0.5) });
            for k in 0..7 { let h = 0.7 + luck(k * 3 + (y * 5.0).to_int()) * 0.5; solid_block(#{ x: sx - 1.4 + k * 0.29, y: y + 0.09 + h / 2.0, z: back + 0.65, w: 0.24, h: h, d: 0.6, round: 0.04, roll: if k == 6 { 12 } else { 0 }, color: mix(["#ff8a8a", "#6fc8ff", "#ffd36a", "#8fe0a8", "#c8a0ff"][(k + y.to_int()) % 5], wall, 0.55) }); }
            solid_ball(#{ x: sx + 1.1, y: y + 0.45, z: back + 0.8, size: 0.72, color: mix("#ff9ec4", wall, 0.55) });
        }
    } else if page == 2 {
        // A floor of clouds
        for i in 0..22 { solid_ball(#{ x: -6.0 + i * 1.05, y: 0.4 + luck(i) * 0.4, z: 0.6 - luck(i * 5) * 2.4, w: 2.4, h: 1.5, d: 2.0, color: mix("#dfe5ff", "#aab6ee", luck(i * 3)) }); }
        for i in 0..12 { solid_ball(#{ x: -8.0 + i * 2.4, y: 1.0 + luck(i + 40) * 1.2, z: -6.0, w: 4.0, h: 3.0, d: 2.0, color: "#8f9ce0" }); }
    } else {
        // A garden by night
        solid_ball(#{ x: 5.0, y: -6.6, z: -1.5, w: 34.0, h: 15.2, d: 9.0, color: "#3f6fa8", look: "grass" });
        for i in 0..3 { solid_ball(#{ x: -5.0 + i * 9.5, y: -1.0, z: -9.0 - i, w: 13.0, h: 8.0 + i, d: 4.0, color: "#2f4a8f", look: "grass" }); }
        for q in [[-0.4, 1.3, "#ff9ec4"], [10.2, 1.6, "#8fe8ff"], [3.6, 0.9, "#ffd86a"], [6.9, 0.8, "#b8a0ff"]] { grow_glowcap(q[0], 0.7, -2.2, q[1], q[1] * 1.6, 0.2, "#dfe4ff", q[2], "glow"); }
        for i in 0..2 { solid_tree(#{ x: [-1.6, 11.8][i], y: 0.6, z: -4.0, w: 3.6, h: 7.0, color: "#3a6aa8", trunk: "#5a4f90", seed: 5 + i }); }
    }
}
