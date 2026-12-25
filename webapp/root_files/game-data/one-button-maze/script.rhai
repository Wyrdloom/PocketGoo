// One Button Maze. The goo sleepwalks through a maze and never stops. At a crossing it goes straight on if it can, or else to its
// right, or else to its left, and with the button pressed it takes the next of those. That's all there is: the whole game,
// its menus too, is played with one button.
//
// Each night has a seed in `seeds` that makes its maze at the first try, so none keeps anybody waiting. After the last, the dreams
// come around again, and today's is one of them. The test file's `find_seeds` finds them again after `make` changes.
// `plan` is a maze: w by d places, each with the ways that are open (1 up, 2 right, 4 down, 8 left), start and way, goal, stars
// to catch, gates ([place, way, beat]), clocks (each a round of 6 places it walks), and doors (pairs of places). Time goes in
// steps, and gates and clocks come back to the same every 6, so what's worked out holds at any speed.

fn theme() { #{ button: "#7a5cf0", good: "#2f9e6a", star: "#ffd45a", path: "#cfe0ff", shade: "#120f33dc" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 8, called: "Night", wild: "Dream", more: "Dreams without end" } }
fn beat() { 6 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, land: 0, speed: 0, guide: false, best_ways: [], scan: 0, scan_time: 0.0, screen_was: "", paused: false, down: false, down_for: 0.0,
        at: 0, from: 0, to: 0, way: 0, face: 0.0, t: 0, steps: 0, part: 0.0, turning: false, going: false, got: 0, trail: [], safe: 0, slip: 0.0, slips: 0, waits: false, won: 0, end: 0.0, says: "", says_time: 0.0
    };
    game.trek.screen = "map";
    game.load(1);
    game.tell("start");
    game
}

/* ---- How it walks ---- */

fn beside(g, place, way) { switch way { 0 => place - g.w, 1 => place + 1, 2 => place + g.w, _ => place - 1 } }
fn is_open(g, place, way) { (g.open[place] & (1 << way)) != 0 }
// The ways to go on from a place: the first without the button, and the second with it
fn ways_on(g, place, way) {
    let all = [];
    for by in [0, 1, 3] { let to = (way + by) % 4; if is_open(g, place, to) { all.push(to); } }
    if all.len() == 0 { all.push((way + 2) % 4); }
    all
}
fn is_shut(g, place, way, t) {
    for gate in g.gates { if (gate[0] == place && gate[1] == way) || (gate[0] == beside(g, place, way) && gate[1] == (way + 2) % 4) { return (t + gate[2]) % 6 < 3; } }
    false
}
fn clock_at(clock, t) { clock[t % 6] }
fn rings(g, from, to, t) {
    for clock in g.clocks { let now = clock_at(clock, t); let next = clock_at(clock, t + 1); if next == to || (now == to && next == from) { return true; } }
    false
}
// Where somebody who comes to a place really is: a moon door leads to its other half, facing its wall
fn through(g, place, way) {
    for door in g.doors { for i in 0..2 { if door[i] == place { let out = door[1 - i]; for w in 0..4 { if is_open(g, out, w) { return [out, (w + 2) % 4]; } } } } }
    [place, way]
}

// How many steps it takes from everywhere, at every beat, with every set of stars: a list by (stars * beats + beat) * 4 * places + place * 4 + way,
// with -1 where it can't be done
fn far_from_home(g) {
    let cells = g.w * g.d; let from = []; let to = []; let into = []; into.pad(cells, []); let at = #{};
    for p in 0..cells { for w in 0..4 {
        let on = ways_on(g, p, w);
        for k in 0..min(on.len(), 2) {
            let next = beside(g, p, on[k]); let real = through(g, next, on[k]); let i = from.len();
            from.push(p * 4 + w); to.push(real[0] * 4 + real[1]); into[next].push(i);
            let way = "" + (p * 4 + on[k]); if at[way] == () { at[way] = [i]; } else { at[way].push(i); }
        }
    } }
    // At each beat, but for what rings, and with a wait where it's shut
    let all = [];
    for b in 0..if g.gates.len() + g.clocks.len() > 0 { 6 } else { 1 } {
        let now = to;
        for clock in g.clocks {
            let here = clock_at(clock, b); let next = clock_at(clock, b + 1);
            for i in into[next] { now[i] = -1; } for i in into[here] { if from[i] / 4 == next { now[i] = -1; } }
        }
        for gate in g.gates {
            if (b + gate[2]) % 6 >= 3 { continue; }
            for way in [gate[0] * 4 + gate[1], beside(g, gate[0], gate[1]) * 4 + (gate[1] + 2) % 4] { for i in at["" + way] ?? [] { now[i] = from[i]; } }
        }
        all.push(now);
    }
    let gets = []; gets.pad(cells * 4, 0); for i in 0..g.stars.len() { for w in 0..4 { gets[g.stars[i] * 4 + w] = 1 << i; } }
    steps_home(from, all, gets, [0, 1, 2, 3].map(|w| g.goal * 4 + w))
}
fn place_in(g, stars, t, place, way) { let beats = if g.gates.len() + g.clocks.len() > 0 { 6 } else { 1 }; (stars * beats + t % beats) * 4 * g.w * g.d + place * 4 + way }

/* ---- Making a maze ---- */

fn size_of(n, last) {
    if n <= 2 { [3, 4] } else if n <= 4 { [4, 5] } else if n <= 8 { [5, 6] } else if n <= 12 { [4, 6] } else if n <= 16 { [5, 6] } else if n <= 20 { [4, 6] }
    else if n <= 24 { [5, 7] } else if n <= 28 { [5, 6] } else if n <= 32 { [5, 7] } else if n <= 36 { [5, 7] } else { [6, 8] }
}
fn open_up(g, place, way) { g.open[place] |= 1 << way; g.open[beside(g, place, way)] |= 1 << ((way + 2) % 4); g }
fn ways_in(g, place) { let all = []; let c = place % g.w; if place >= g.w { all.push(0); } if c < g.w - 1 { all.push(1); } if place < g.w * (g.d - 1) { all.push(2); } if c > 0 { all.push(3); } all }
fn count_ways(m) { (m & 1) + ((m >> 1) & 1) + ((m >> 2) & 1) + ((m >> 3) & 1) }

fn make(plan) {
    let n = plan.number; let size = size_of(n, 40); let land = if n > 40 { 4 } else { (n - 1) / 8 }; let late = (n - 1) % 8 >= 4;
    let g = #{ w: size[0], d: size[1], open: [], start: 0, way: 0, goal: 0, stars: [], gates: [], clocks: [], doors: [], best: 0, presses: 0 };
    let cells = g.w * g.d; g.open.pad(cells, 0);
    let want = [[0, 0, 0, 0], [if late { 3 } else { 2 }, 0, 0, 0], [1, if late { 3 } else { 2 }, 0, 0], [if late { 2 } else { 1 }, 0, if late { 2 } else { 1 }, 0], [if late { 2 } else { 1 }, if late { 2 } else { 1 }, if late { 1 } else { 0 }, if late { 2 } else { 1 }]][land];
    // A maze without rounds first, then most of its dead ends are opened
    let been = [random(cells)]; let seen = []; seen.pad(cells, false); seen[been[0]] = true;
    while been.len() > 0 {
        let here = been[been.len() - 1]; let to = []; for w in ways_in(g, here) { if !seen[beside(g, here, w)] { to.push(w); } }
        if to.len() == 0 { been.pop(); continue; }
        let w = to[random(to.len())]; g = open_up(g, here, w); let next = beside(g, here, w); seen[next] = true; been.push(next);
    }
    let ends = shuffled(dead_ends(g)); if ends.len() < want[3] * 2 { return (); }
    // (Some stay as they are, for the moon doors)
    let kept = ends.extract(0, want[3] * 2);
    for p in ends { if kept.contains(p) { continue; } if count_ways(g.open[p]) == 1 && random(100) < 88 { let to = []; for w in ways_in(g, p) { if !is_open(g, p, w) && !kept.contains(beside(g, p, w)) { to.push(w); } } if to.len() > 0 { g = open_up(g, p, to[random(to.len())]); } } }
    ends = shuffled(dead_ends(g));
    if ends.len() < want[3] * 2 { return (); }
    for i in 0..want[3] {
        // (The halves of a door are well apart)
        let a = ends.pop(); let best = -1; let far = 0;
        for i in 0..ends.len() { let d = abs(ends[i] % g.w - a % g.w) + abs(ends[i] / g.w - a / g.w); if d > far { far = d; best = i; } }
        if far < 3 { return (); }
        g.doors.push([a, ends.remove(best)]);
    }
    let taken = []; for d in g.doors { taken += d; }
    let start = cells - 1 - random(g.w); if taken.contains(start) { return (); }
    g.start = start; taken.push(start);
    // (It sets off by itself, so there has to be only one way to)
    let found = false; for w in 0..4 { let on = ways_on(g, start, w); if on.len() == 1 && is_open(g, start, on[0]) && !found { g.way = w; found = true; } }
    if !found { return (); }
    // How far everything is from there, and the way to it
    let far = []; far.pad(cells * 4, -1); let from = []; from.pad(cells * 4, -1); let line = [start * 4 + g.way]; far[line[0]] = 0; let i = 0; let last = line[0];
    while i < line.len() {
        let s = line[i]; let p = s / 4; let on = ways_on(g, p, s % 4); for k in 0..min(on.len(), 2) { let w = on[k]; let real = through(g, beside(g, p, w), w); let to = real[0] * 4 + real[1]; if far[to] < 0 { far[to] = far[s] + 1; from[to] = s; line.push(to); } }
        i += 1;
    }
    let near = []; near.pad(cells, 999); for s in line { near[s / 4] = min(near[s / 4], far[s]); }
    let goal = -1; let most = 0; for p in 0..cells { if near[p] < 999 && near[p] > most && !taken.contains(p) && count_ways(g.open[p]) < 3 && abs(p % g.w - start % g.w) + abs(p / g.w - start / g.w) > 2 { most = near[p]; goal = p; } }
    if goal < 0 { return (); }
    g.goal = goal; taken.push(goal);
    let road = []; for s in line { if s / 4 == goal && far[s] == most { let k = s; while k >= 0 { road.push(k / 4); k = from[k]; } break; } }
    road.reverse();
    let free = []; for p in 0..cells { if near[p] < 999 && near[p] > 1 && !taken.contains(p) { free.push(p); } } free = shuffled(free);
    for i in 0..want[0] { if free.len() == 0 { return (); } g.stars.push(free.pop()); }
    // Clocks go up and down straight halls of four places, or around a small round
    let halls = [];
    for p in 0..cells { for w in [1, 2] {
        let all = [p]; let here = p; for k in 0..3 { if is_open(g, here, w) { here = beside(g, here, w); all.push(here); } }
        let fine = all.len() == 4; let meets = false; for q in all { if taken.contains(q) || g.stars.contains(q) || near[q] < 3 { fine = false; } if road.contains(q) { meets = true; } }
        if fine && meets { halls.push([all[0], all[1], all[2], all[3], all[2], all[1]]); }
    } }
    halls = shuffled(halls);
    for i in 0..want[2] {
        while halls.len() > 0 && any_shared(g.clocks, halls[halls.len() - 1]) { halls.pop(); }
        if halls.len() == 0 { return (); }
        g.clocks.push(halls.pop());
    }
    let steps = []; for i in 2..road.len() - 1 { let a = road[i]; let b = road[i + 1]; for w in 0..4 { if is_open(g, a, w) && beside(g, a, w) == b { steps.push([a, w]); } } }
    steps = shuffled(steps);
    for i in 0..want[1] {
        if steps.len() == 0 { return (); }
        let s = steps.pop();
        let next = beside(g, s[0], s[1]); if any_shared(g.clocks, [s[0], next]) { return (); }
        for k in g.gates { if [s[0], next].contains(k[0]) || [s[0], next].contains(beside(g, k[0], k[1])) { return (); } }
        g.gates.push([s[0], s[1], random(6)]);
    }
    // What's quick to see comes first: whoever never presses doesn't get home, and everything can be reached from everywhere
    if walks_itself(g) || !all_reached(g, line) { return (); }
    let table = far_from_home(g);
    let s = place_in(g, 0, 0, g.start, g.way); let best = table[s];
    if best < [5, 9, 9, 11, 13][land] + if late { 3 } else { 0 } { return (); }
    // Nobody may be stuck, wherever they get to: at some beat there's a way home (and an alarm clock on it only costs a moment)
    let cd = cells * 4; let beats = if want[1] + want[2] > 0 { 6 } else { 1 };
    for j in line { for has in 0..(1 << g.stars.len()) { let fine = false; for b in 0..beats { if table[(has * beats + b) * cd + j] >= 0 { fine = true; break; } } if !fine { return (); } } }
    // The best way needs the button now and then
    let place = g.start; let way = g.way; let got = 0; let t = 0; let presses = 0;
    while t < best {
        let on = ways_on(g, place, way); let left = best - t - 1; let done = false;
        for k in 0..min(on.len(), 2) {
            if is_shut(g, place, on[k], t) { if table[place_in(g, got, t + 1, place, way)] == left { done = true; break; } continue; }
            let to = beside(g, place, on[k]); if rings(g, place, to, t) { continue; }
            let real = through(g, to, on[k]); let has = got; let i = g.stars.index_of(real[0]); if i >= 0 { has |= 1 << i; }
            if left == 0 { if real[0] == g.goal { done = true; presses += k; break; } } else if !(real[0] == g.goal && has == (1 << g.stars.len()) - 1) && table[place_in(g, has, t + 1, real[0], real[1])] == left { place = real[0]; way = real[1]; got = has; presses += k; done = true; break; }
        }
        if !done { return (); }
        t += 1;
    }
    if presses < [2, 3, 3, 3, 4][land] - if n < 3 { 1 } else { 0 } { return (); }
    g.best = best; g.presses = presses;
    g
}
// Whether the bed and every star can be reached from all the places in a list, each place * 4 + way, but for gates and clocks
fn all_reached(g, line) {
    let before = []; before.pad(g.w * g.d * 4, ());
    for s in line { let on = ways_on(g, s / 4, s % 4); for k in 0..min(on.len(), 2) { let real = through(g, beside(g, s / 4, on[k]), on[k]); let to = real[0] * 4 + real[1]; if before[to] == () { before[to] = [s]; } else { before[to].push(s); } } }
    for goal in [g.goal] + g.stars {
        let seen = []; seen.pad(before.len(), false); let next = []; for w in 0..4 { seen[goal * 4 + w] = true; next.push(goal * 4 + w); }
        while next.len() > 0 { let s = next.pop(); if before[s] != () { for p in before[s] { if !seen[p] { seen[p] = true; next.push(p); } } } }
        for s in line { if !seen[s] { return false; } }
    }
    true
}
fn walks_itself(g) {
    let place = g.start; let way = g.way; let got = 0; let all = (1 << g.stars.len()) - 1;
    for t in 0..240 {
        let to = ways_on(g, place, way)[0]; if is_shut(g, place, to, t) { continue; }
        let next = beside(g, place, to); if rings(g, place, next, t) { return false; }
        let real = through(g, next, to); place = real[0]; way = real[1]; let i = g.stars.index_of(place); if i >= 0 { got |= 1 << i; }
        if place == g.goal && got == all { return true; }
    }
    false
}
fn dead_ends(g) { let all = []; for p in 0..g.open.len() { if count_ways(g.open[p]) == 1 { all.push(p); } } all }
fn any_shared(lists, places) { for list in lists { for p in list { if places.contains(p) { return true; } } } false }

/* ---- Playing ---- */

fn load(n) {
    this.plan = { let seeds = content("seeds"); let k = if n == 0 { 41 + today() % (seeds.len() - 40) } else if n > seeds.len() { 41 + (n - 41) % (seeds.len() - 40) } else { n }; make_level(k, seeds[k - 1]) };
    this.land = if n == 0 { today() % 5 } else if n > trek_last() { (n - trek_last() - 1) % 5 } else { trek_page(n) };
    let g = this.plan;
    this.at = g.start; this.from = g.start; this.to = g.start; this.way = g.way; this.face = face_of(g.way); this.t = 0; this.steps = 0; this.part = 0.0; this.turning = false; this.going = false; this.got = 0;
    this.trail = []; this.safe = 0; this.slip = 0.0; this.slips = 0; this.waits = false; this.won = 0; this.end = 0.0; this.says_time = 0.0; this.paused = false; this.setup += 1; this.best_ways = []; this.guide = false; this.scan = 0; this.scan_time = 0.0;
}
fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); } else if n > 1 && n % 8 == 1 { this.tell("land" + this.land); }
}
// (Never quite away from the player, so its face shows)
fn face_of(way) { [18.0, 42.0, 0.0, 318.0][way] }
fn step_time() { [1.0, 0.68, 0.44][this.speed] }
fn all_stars() { (1 << this.plan.stars.len()) - 1 }
fn stars_for(steps) { let best = this.plan.best; if steps <= best + max(2, best / 7) { 3 } else if steps <= best * 2 { 2 } else { 1 } }
fn say(words) { this.says = words; this.says_time = 2.6; }

// The button, wherever it's pressed
fn push_it() {
    if this.won > 0 || this.slip > 0.0 { return false; }
    if !this.going { this.going = true; sound("go"); this.set_off(); return true; }
    this.turning = !this.turning; sound(if this.turning { "turn" } else { "tap" });
    true
}
// Goes on from the place it has come to
fn set_off() {
    let g = this.plan; let on = ways_on(g, this.at, this.way); let to = if this.turning && on.len() > 1 { on[1] } else { on[0] };
    this.from = this.at; this.part = 0.0;
    if is_shut(g, this.at, to, this.t) { this.to = this.at; this.waits = true; return; }
    this.waits = false;
    if on.len() > 1 { this.turning = false; }
    this.trail.push([this.at, this.way]); if this.trail.len() > 4 { this.trail.remove(0); }
    this.to = beside(g, this.at, to); this.way = to;
}
fn arrive() {
    let g = this.plan; this.t += 1; this.steps += 1; if this.safe > 0 { this.safe -= 1; }
    if !this.waits {
        let real = through(g, this.to, this.way);
        if real[0] != this.to { sound("door"); this.face = face_of((real[1] + 2) % 4); }
        this.at = real[0]; this.way = real[1];
        let i = g.stars.index_of(this.at);
        if i >= 0 && (this.got & (1 << i)) == 0 { this.got |= 1 << i; let p = this.on_floor(this.at, 0.6); burst(p.x, p.y, "star", 16); sound("star"); }
        if this.at == g.goal {
            if this.got == this.all_stars() {
                this.won = this.stars_for(this.steps); this.trek_won(this.won); this.end = 2.2; this.from = this.at; this.to = this.at; this.part = 0.0;
                sound("win"); fireworks(["star", "button", "light"], 0.25); return;
            }
            this.say("Catch every star before bed");
        }
    }
    this.set_off();
}
fn wake_up() {
    let back = this.trail[0]; this.slips += 1; this.slip = 1.0; this.turning = false; sound("ring"); shake(0.4);
    let p = this.spot_now(); let q = on_view_of(this, p[0], 0.8, p[1]); burst(q.x, q.y, "light", 14);
    this.from = this.to; this.at = back[0]; this.way = back[1]; this.trail = [back]; this.safe = 4;
    if this.slips % 3 == 0 { this.say("Hold the button for help"); }
}

fn on_frame(seconds) {
    this.time += seconds;
    if demo() { if this.demo_trek(seconds, 18, this.trek.screen == "end") { return true; } if this.trek.screen == "play" { this.demo_press(seconds); } }
    // One button held down stops for a rest
    let pressed = held(" ") || held("Enter");
    if !pressed { this.down = false; this.down_for = 0.0; } else if this.down && this.trek.screen == "play" && !this.paused && this.won == 0 && !this.talking() { this.down_for += seconds; if this.down_for > 0.9 { this.down_for = -1000.0; this.pause(); } }
    if this.talk_frame(seconds) { return true; }
    let screen = if this.paused { "rest" } else { this.trek.screen };
    if screen != this.screen_was { this.screen_was = screen; this.scan = 0; this.scan_time = -1.5; }
    if screen != "play" { this.scan_time += seconds; let wait = [2.2, 1.6, 1.1][this.speed]; if this.scan_time > wait { this.scan_time = 0.0; this.scan = (this.scan + 1) % this.choices().len(); } return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won > 0 { this.end -= seconds; if this.end <= 0.0 { this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } } return true; }
    if !this.going { return true; }
    let time = this.step_time();
    if this.slip > 0.0 {
        this.slip -= seconds / (time * 2.0);
        if this.slip <= 0.0 { this.slip = 0.0; this.t += 2; this.steps += 2; this.set_off(); }
        return true;
    }
    let before = this.part; this.part += seconds / time;
    if before < 0.5 && this.part >= 0.5 && this.safe == 0 && rings(this.plan, this.from, this.to, this.t) { this.wake_up(); return true; }
    let want = face_of(if this.waits { ways_on(this.plan, this.at, this.way)[0] } else { this.way }); let by = (want - this.face + 540.0) % 360.0 - 180.0; this.face = (this.face + by * min(1.0, seconds / time * 5.0) + 360.0) % 360.0;
    if this.part >= 1.0 { let over = this.part - 1.0; this.arrive(); if this.won == 0 { this.part = min(over, 0.4); } }
    true
}

/* ---- A demo ---- */

// Presses before a crossing where the best way isn't the first one
fn demo_press(seconds) {
    let g = this.plan;
    if this.auto.setup != this.setup { this.auto.setup = this.setup; this.auto.rest = 0.0; this.speed = 1; this.home_ways = (); return; }
    if this.home_ways == () { this.home_ways = far_from_home(g); }
    this.auto.rest += seconds;
    if !this.going { if this.auto.rest > 1.5 { this.push_it(); } return; }
    if this.part < 0.4 || this.slip > 0.0 || this.won > 0 { return; }
    let t = this.t + 1; let real = if this.waits { [this.at, this.way] } else { through(g, this.to, this.way) }; let place = real[0]; let way = real[1];
    let got = this.got; let i = g.stars.index_of(place); if i >= 0 { got |= 1 << i; }
    if place == g.goal && got == this.all_stars() { return; }
    let on = ways_on(g, place, way); if on.len() < 2 { return; }
    let least = 9999; let want = 0;
    for k in 0..2 {
        let to = beside(g, place, on[k]);
        let far = if is_shut(g, place, on[k], t) { this.home_ways[place_in(g, got, t + 1, place, way)] } else if rings(g, place, to, t) { -1 } else {
            let next = through(g, to, on[k]); let has = got; let j = g.stars.index_of(next[0]); if j >= 0 { has |= 1 << j; }
            if next[0] == g.goal && has == this.all_stars() { 0 } else { this.home_ways[place_in(g, has, t + 1, next[0], next[1])] }
        };
        if far >= 0 && far < least { least = far; want = k; }
    }
    if this.turning != (want == 1) { this.push_it(); }
}

/* ---- One button for everything ---- */

fn pause() { if this.paused || this.won > 0 { return false; } this.paused = true; this.turning = false; sound("tap"); true }
fn rest_spots() {
    let all = []; let names = [["shut", "Go on"], ["guide", if this.guide { "Blink is guiding" } else { "Let Blink guide" }], ["speed", "Speed: " + ["Calm", "Steady", "Quick"][this.speed]], ["again", "Start this night again"], ["map", "The map"]];
    for i in 0..names.len() { all.push(#{ id: names[i][0], x: 0.14, y: 0.42 + i * 0.165, w: 0.72, h: 0.14, label: names[i][1] }); }
    all
}
fn speed_spot() { #{ id: "speed", x: 0.7, y: 0.18, w: 0.27, h: 0.09, label: "Speed: " + ["Calm", "Steady", "Quick"][this.speed] } }
// What the button goes through by itself on a menu, one after the other
fn choices() {
    if this.paused { return this.rest_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = []; let map = this.trek_spots();
    for id in ["play", "today", "speed", "after", "before"] { if id == "speed" { all.push(this.speed_spot()); } for s in map { if s.id == id { all.push(s); } } }
    all
}
fn choose() { let all = this.choices(); let s = all[this.scan % all.len()]; this.on_spot(s.id) }

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.paused { return this.rest_spots(); }
    if this.on_map() { let all = this.trek_spots(); all.push(this.speed_spot()); return all; }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    [#{ id: "rest", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Stop for a rest" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if id == "speed" { this.speed = (this.speed + 1) % 3; this.scan_time = -1.0; sound("tap"); return "keep"; }
    if this.paused {
        if id == "guide" { this.guide = !this.guide; this.best_ways = if this.guide { far_from_home(this.plan) } else { [] }; this.paused = false; sound("star"); return "keep"; }
        this.paused = false; if id == "shut" { sound("tap"); return "keep"; }
        return this.trek_spot(id);
    }
    if id == "rest" { return if this.pause() { "keep" } else { false }; }
    this.trek_spot(id)
}
fn on_press(x, y) {
    if this.talking() { return this.talk_key("Enter"); }
    if this.paused || this.trek.screen != "play" { return if this.choose() != false { "keep" } else { false }; }
    this.push_it()
}
fn on_hold(x, y) { if this.trek.screen == "play" && !this.talking() { return this.pause(); } false }
fn on_key(key) {
    let button = key == " " || key == "Enter";
    if button { if this.down { return true; } this.down = true; }
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.paused || this.trek.screen != "play" {
        let n = this.choices().len();
        if button { return this.choose(); }
        if key == "ArrowDown" || key == "ArrowRight" { this.scan = (this.scan + 1) % n; this.scan_time = -4.0; sound("tap"); return true; }
        if key == "ArrowUp" || key == "ArrowLeft" { this.scan = (this.scan + n - 1) % n; this.scan_time = -4.0; sound("tap"); return true; }
        if this.paused && (key == "m" || key == "Escape" || key == "Backspace" || key == "p") { return this.on_spot("shut"); }
        if this.trek.screen == "end" { if key == "r" { return this.on_spot("again"); } if key == "m" { return this.on_spot("map"); } }
        if this.trek.screen == "map" && !this.paused && key == "t" { return this.on_spot("today"); }
        return if key == "s" { this.on_spot("speed") } else { false };
    }
    if key == "m" || key == "p" || key == "Escape" || key == "Backspace" { return this.pause(); }
    if key == "s" { return this.on_spot("speed"); }
    if key == "r" { return if this.won == 0 { this.trek_play(this.trek.level) } else { false }; }
    if button || key.starts_with("Arrow") || key.len() == 1 { return this.push_it(); }
    false
}

fn status() { if this.on_map() { "" } else if !this.going { this.trek_name() + ". Press to set off" } else { this.trek_name() + ". Steps: " + this.steps + (if this.turning { ". Turning at the next crossing" } else { "" }) } }
fn finished() { false }
fn share() { if this.trek.screen == "end" { "I sleepwalked home in " + counted(this.steps, "step") + " with one button, in One Button Maze!" } else { counted(this.trek_total(), "star") + " in One Button Maze!" } }

/* ---- Drawing ---- */

fn gap() { 1.5 }
fn wide_of(g) { max(g.w * 1.5 + 0.7, (g.d * 1.5 * 0.743 + 1.5) / 1.14) }
fn place_x(g, place) { (place % g.w - (g.w - 1) / 2.0) * 1.5 }
fn place_z(g, place) { (place / g.w - (g.d - 1) / 2.0) * 1.5 }
// Where a point of the scene is on the view, for what's drawn over it. The camera looks down by 48 degrees
fn on_view_of(me, x, y, z) { let wide = wide_of(me.plan); #{ x: 0.5 + x / wide, y: 0.8 + (z * 0.743 - (y - 0.2) * 0.669) / wide } }
fn on_floor(place, up) { on_view_of(this, place_x(this.plan, place), up, place_z(this.plan, place)) }
fn spot_now() {
    let g = this.plan; let k = max(0.0, min(1.0, this.part)); let a = [place_x(g, this.from), place_z(g, this.from)]; let b = [place_x(g, this.to), place_z(g, this.to)];
    if this.slip > 0.0 { let c = [place_x(g, this.at), place_z(g, this.at)]; let u = 1.0 - this.slip; return [a[0] + (c[0] - a[0]) * u, a[1] + (c[1] - a[1]) * u]; }
    [a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k]
}

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.land }; let look = content("lands")[page]; let g = this.plan; let wide = wide_of(g);
    camera_flat(0, 0.2 + 22.29, 20.07, 0, 0.2, 0, wide);
    sky(look.sky[0], look.sky[1]); sunlight(-0.5, 0.75, 0.35, 0.8);
    if model("maze", this.setup * 8 + page) { draw_maze(g, look); end_model(); }
    solid_model("maze", #{ x: 0, y: 0, z: 0 });
    this.draw_things(look);
    if this.on_map() {
        plain_rect(-2.0, -1.0, 5.0, 4.0, "#120f3370"); this.draw_trek();
        let s = this.speed_spot(); draw_button(s, ["Calm", "Steady", "Quick"][this.speed], paint("shade"), true);
        this.draw_scan(); this.draw_talk(); return;
    }
    if this.trek.screen == "end" {
        if !this.talking() { this.draw_trek_end(#{ title: ["Home to bed!", "Sweet dreams!", "Sound asleep!"][this.won - 1], good: true, stars: this.won, goo: "hero", mood: "asleep", says: counted(this.steps, "step") + ". The best is " + g.best + "." }); this.draw_scan(); }
        this.draw_talk(); return;
    }
    if this.talking() { this.draw_talk(); return; }
    badge(this.trek_name(), 0.17, 0.03, 0.3); badge("Steps " + this.steps, 0.485, 0.03, 0.24); star_badge(this.stars_for(this.steps + if this.won > 0 { 0 } else { 1 }), 0.74, 0.03, 0.23);
    rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("button")); for i in 0..2 { rect(0.063 + i * 0.03, 0.06, 0.02, 0.06, 0.008, "#ffffff"); }
    this.draw_button_below();
    if this.paused {
        plain_rect(-2.0, -1.0, 5.0, 4.0, "#120f3390"); rect(0.06, 0.24, 0.88, 1.05, 0.07, paint("shade")); rect(0.07, 0.25, 0.86, 1.03, 0.062, paint("panel"));
        text("Taking a rest", 0.5, 0.335, 0.072, "ink");
        let all = this.rest_spots(); for i in 0..all.len() { draw_button(all[i], all[i].label, if i == 0 { paint("good") } else { paint("button") }, true); }
        this.draw_scan();
    }
}
// What the button would choose now
fn draw_scan() {
    if this.talking() { return; }
    let all = this.choices(); let s = all[this.scan % all.len()]; let w = 0.012 + 0.005 * wave(1.6, 0);
    frame(s.x - 0.014, s.y - 0.014, s.w + 0.028, s.h + 0.028, 0.055, w, paint("star"));
}
fn draw_button_below() {
    let words = if this.won > 0 { "Good night!" } else if !this.going { "Press to set off" } else if this.slip > 0.0 { "Whoops, awake!" } else if this.says_time > 0.0 { this.says } else if this.waits { "Waiting" } else if this.turning { "Turning" } else { "Press to turn" };
    let on = this.turning || !this.going; let low = if this.turning { 0.008 } else { 0.0 };
    rect(0.14, 1.405, 0.72, 0.15, 0.075, paint("shade")); rect(0.15, 1.412 + low, 0.7, 0.13 - low, 0.066, if this.won > 0 { paint("good") } else if on { paint("star") } else { paint("button") });
    let ink = if on && this.won == 0 { "#2b2050" } else { "#ffffff" };
    let way = -1;
    if this.going && this.won == 0 && this.slip == 0.0 && this.says_time <= 0.0 { let next = this.next_crossing(); if next != () { way = next[1]; } }
    if way >= 0 { plain_sign("arrow", 0.2, 1.435 + low, 0.085, 0.085, ink, way * 90.0 - 90.0); text(words, 0.55, 1.478 + low, fits(words, 0.48, 0.06), ink); } else { text(words, 0.5, 1.478 + low, fits(words, 0.62, 0.06), ink); }
}
// The next place where the button makes a difference, with the way it takes there
fn next_crossing() {
    let g = this.plan; let place = this.to; let way = this.way; let real = through(g, place, way); place = real[0]; way = real[1];
    for i in 0..14 { let on = ways_on(g, place, way); if on.len() > 1 { return [place, on[1]]; } way = on[0]; let real = through(g, beside(g, place, way), way); place = real[0]; way = real[1]; }
    ()
}

fn draw_maze(g, look) {
    let w = g.w * 1.5; let d = g.d * 1.5;
    solid_block(#{ x: 0, y: -1.0, z: 0, w: 60, h: 1, d: 60, color: look.ground, look: look.ground_look });
    solid_block(#{ x: 0, y: -0.3, z: 0, w: w + 0.5, h: 0.6, d: d + 0.5, round: 0.12, color: look.edge });
    for p in 0..g.w * g.d { solid_block(#{ x: place_x(g, p), y: -0.02, z: place_z(g, p), w: 1.46, h: 0.08, d: 1.46, round: 0.04, color: look.floor[(p % g.w + p / g.w) % 2] }); }
    // Walls along the halls, each as long as it goes on. One is between two places when neither is open to the other
    for r in 0..g.d + 1 { let from = -1; for c in 0..g.w + 1 {
        let wall = c < g.w && if r == 0 || r == g.d { true } else { !is_open(g, r * g.w + c, 0) };
        if wall && from < 0 { from = c; } if !wall && from >= 0 { draw_wall(((from + c) / 2.0 - g.w / 2.0) * 1.5, (r - g.d / 2.0) * 1.5, (c - from) * 1.5 + 0.3, 0.3, look); from = -1; }
    } }
    for c in 0..g.w + 1 { let from = -1; for r in 0..g.d + 1 {
        let wall = r < g.d && if c == 0 || c == g.w { true } else { !is_open(g, r * g.w + c, 3) };
        if wall && from < 0 { from = r; } if !wall && from >= 0 { draw_wall((c - g.w / 2.0) * 1.5, ((from + r) / 2.0 - g.d / 2.0) * 1.5, 0.3, (r - from) * 1.5 + 0.3, look); from = -1; }
    } }
    // Things that belong there, outside the walls
    for i in 0..26 {
        let a = luck(i + 3); let side = i % 4; let x = (luck(i * 7 + 1) - 0.5) * (w + 6.0); let z = (if side % 2 == 0 { -1 } else { 1 }) * (d / 2.0 + 1.3 + a * 2.6);
        if side > 1 { x = (if side == 2 { -1 } else { 1 }) * (w / 2.0 + 0.9 + a * 1.5); z = (luck(i * 5 + 2) - 0.5) * (d + 5.0); }
        let s = 0.7 + luck(i + 11) * 0.7;
        switch look.around { "trees" => solid_tree(#{ x: x, y: -0.5, z: z, w: 1.5 * s, h: 1.9 * s, color: look.wall, trunk: "#6a4a3c", seed: i }), "crystals" => { for k in 0..3 { solid_can(#{ x: x + (k - 1) * 0.3 * s, y: 0.1 * s, z: z, w: 0.36 * s, h: (1.5 - abs(k - 1) * 0.6) * s, top: 0.1, sides: 6, roll: (1 - k) * 16, color: look.top }); } }, "gears" => { solid_can(#{ x: x, y: -0.3, z: z, w: 1.5 * s, h: 0.3, color: look.top }); solid_can(#{ x: x, y: -0.12, z: z, w: 0.5 * s, h: 0.3, color: look.wall }); for k in 0..8 { solid_block(#{ x: x + sin(k * 0.785) * 0.8 * s, y: -0.3, z: z + cos(k * 0.785) * 0.8 * s, w: 0.26 * s, h: 0.3, d: 0.26 * s, turn: k * 45, color: look.top }); } }, "houses" => { stand_box(x, -0.5, z, 1.2 * s, 1.0 * s, 1.0 * s, look.top); solid_block(#{ x: x, y: 0.55 * s - 0.2, z: z, w: 1.4 * s, h: 0.24, d: 1.2 * s, round: 0.08, color: look.wall }); put_box(x - 0.2 * s, -0.1, z + 0.5 * s, 0.26 * s, 0.34 * s, 0.05, "#ffe27a"); }, _ => { solid_ball(#{ x: x, y: -0.35, z: z, w: 1.2 * s, h: 0.8 * s, d: 1.1 * s, color: look.wall, look: "grass" }); grow_toadstool(x + 0.5 * s, -0.5, z + 0.5 * s, 0.7 * s, look.top); } }
    }
    for i in 0..2 { for door in g.doors { let p = door[i]; let k = g.doors.index_of(door); solid_can(#{ x: place_x(g, p), y: 0.05, z: place_z(g, p), w: 1.24, h: 0.08, color: ["#ffd45a", "#6ff0d8"][k], look: "glow" }); solid_can(#{ x: place_x(g, p), y: 0.075, z: place_z(g, p), w: 1.0, h: 0.08, color: "#2a1f66" }); } }
    // The bed
    let x = place_x(g, g.goal); let z = place_z(g, g.goal);
    solid_block(#{ x: x, y: 0.16, z: z, w: 0.94, h: 0.24, d: 1.16, round: 0.08, color: "#ffffff" }); solid_block(#{ x: x, y: 0.28, z: z + 0.18, w: 0.98, h: 0.2, d: 0.78, round: 0.09, color: "#ff6f9f" }); solid_block(#{ x: x, y: 0.3, z: z - 0.17, w: 0.98, h: 0.18, d: 0.14, round: 0.06, color: "#ffd0e0" }); solid_ball(#{ x: x, y: 0.34, z: z - 0.4, w: 0.7, h: 0.22, d: 0.34, color: "#e8f2ff" }); solid_block(#{ x: x, y: 0.35, z: z - 0.62, w: 1.0, h: 0.7, d: 0.1, round: 0.05, color: "#7a5cf0" });
}
fn draw_wall(x, z, w, d, look) {
    solid_block(#{ x: x, y: 0.22, z: z, w: w, h: 0.52, d: d, round: 0.1, color: look.wall, look: look.wall_look });
    if look.cap { solid_block(#{ x: x, y: 0.5, z: z, w: w + 0.05, h: 0.1, d: d + 0.05, round: 0.045, color: look.top }); }
}

fn draw_things(look) {
    let g = this.plan; let time = this.step_time(); let part = max(0.0, min(1.0, this.part));
    if this.slip > 0.0 { part = 0.5; }
    for i in 0..g.stars.len() { if (this.got & (1 << i)) == 0 { let x = place_x(g, g.stars[i]); let z = place_z(g, g.stars[i]); let p = this.on_floor(g.stars[i], 0.45 + 0.08 * wave(1.8, i)); let size = 0.95 / wide_of(g); sign("star", p.x - size / 2.0, p.y - size / 2.0, size, size, "#ffd45a", 10.0 * wave(2.6, i)); solid_can(#{ x: x, y: 0.04, z: z, w: 0.62, h: 0.03, color: "#fff2b0", look: "glow" }); } }
    // Gates sink into the floor when they open. Their lamps count the steps until they change
    for gate in g.gates {
        let x = (place_x(g, gate[0]) + place_x(g, beside(g, gate[0], gate[1]))) / 2.0; let z = (place_z(g, gate[0]) + place_z(g, beside(g, gate[0], gate[1]))) / 2.0; let turn = if gate[1] % 2 == 1 { 90 } else { 0 };
        let now = (this.t + gate[2]) % 6; let up = if now < 3 { if now == 0 { min(1.0, part * 5.0) } else { 1.0 } } else if now == 3 { max(0.0, 1.0 - part * 5.0) } else { 0.0 };
        if model("gate") { for i in 0..5 { solid_can(#{ x: (i - 2) * 0.25, y: 0.0, z: 0.0, w: 0.13, h: 0.66, color: "#ff5f7a" }); } solid_block(#{ x: 0, y: 0.22, z: 0, w: 1.2, h: 0.12, d: 0.16, round: 0.04, color: "#ffffff" }); solid_block(#{ x: 0, y: -0.08, z: 0, w: 1.2, h: 0.12, d: 0.16, round: 0.04, color: "#ffffff" }); end_model(); }
        solid_model("gate", #{ x: x, y: -0.34 + 0.68 * up, z: z, turn: turn });
        for i in 0..3 { let on = i >= now % 3; let k = (i - 1) * 0.28; solid_ball(#{ x: x + if turn == 0 { k } else { 0.0 }, y: 0.14, z: z + if turn == 0 { 0.0 } else { k }, size: 0.23, color: if !on { "#5a5470" } else if now < 3 { "#ff5f7a" } else { "#6ff08a" }, look: if on { "glow" } else { "plain" } }); }
    }
    for i in 0..g.clocks.len() {
        let c = g.clocks[i]; for k in 0..4 { solid_can(#{ x: place_x(g, c[k]), y: 0.035, z: place_z(g, c[k]), w: 0.3, h: 0.03, color: "#ff9f5a" }); }
        let a = clock_at(c, this.t); let b = clock_at(c, this.t + 1); let x = place_x(g, a) + (place_x(g, b) - place_x(g, a)) * part; let z = place_z(g, a) + (place_z(g, b) - place_z(g, a)) * part;
        let ring = if this.slip > 0.0 { wave(14.0, i) * 9.0 } else { 0.0 };
        if model("clock") {
            solid_can(#{ x: 0, y: 0.46, z: 0, w: 0.8, h: 0.34, tilt: 62, color: "#ff7a3f" }); solid_can(#{ x: 0, y: 0.5, z: 0.07, w: 0.64, h: 0.34, tilt: 62, color: "#ffffff" });
            for s in [-1, 1] { solid_ball(#{ x: s * 0.27, y: 0.83, z: -0.16, w: 0.32, h: 0.26, d: 0.32, roll: -s * 28, color: "#ffd45a" }); solid_ball(#{ x: s * 0.2, y: 0.1, z: 0.08, w: 0.2, h: 0.16, d: 0.28, color: "#ff7a3f" }); solid_ball(#{ x: s * 0.13, y: 0.61, z: 0.2, size: 0.1, color: "#2b2050" }); solid_block(#{ x: s * 0.14, y: 0.71, z: 0.13, w: 0.17, h: 0.05, d: 0.05, roll: -s * 24, color: "#2b2050" }); }
            solid_block(#{ x: 0, y: 0.47, z: 0.27, w: 0.2, h: 0.05, d: 0.05, color: "#2b2050" }); end_model();
        }
        solid_model("clock", #{ x: x, y: abs(wave(time, i)) * 0.07, z: z, roll: wave(time * 2.0, i) * 7.0 + ring });
    }
    // Where it goes from here: up to the next crossing, and one step on
    if this.trek.screen == "play" && this.won == 0 && this.slip == 0.0 {
        let place = this.to; let way = this.way; let turned = this.turning; let real = through(g, place, way); place = real[0]; way = real[1];
        for i in 0..9 {
            let on = ways_on(g, place, way); let crossing = on.len() > 1; let to = if crossing && turned { on[1] } else { on[0] };
            let x = place_x(g, place); let z = place_z(g, place); let dx = [0, 1, 0, -1][to]; let dz = [-1, 0, 1, 0][to];
            if crossing {
                // Both ways, the one it takes in light, and an arrow's head on it
                for k in 0..2 { let w = on[k]; let taken = w == to; let ax = [0, 1, 0, -1][w]; let az = [-1, 0, 1, 0][w]; for q in 0..2 { let e = 0.32 + q * 0.26; solid_can(#{ x: x + ax * e, y: 0.045, z: z + az * e, w: if taken { 0.24 } else { 0.13 }, h: 0.035, color: if taken { "#ffffff" } else { "#b8b0e8" }, look: if taken { "glow" } else { "plain" } }); } if taken { for s in [-1, 1] { solid_block(#{ x: x + ax * 0.94 - az * s * 0.13, y: 0.07, z: z + az * 0.94 + ax * s * 0.13, w: 0.13, h: 0.06, d: 0.46, round: 0.03, turn: [0, 90, 180, 270][w] + s * 45, color: if this.turning { "#ffd45a" } else { "#ffffff" }, look: "glow" }); } } }
                if this.best_ways.len() > 0 { this.draw_guide(place, way, on, i); }
                break;
            }
            for q in 0..2 { let e = 0.3 + q * 0.5; solid_can(#{ x: x + dx * e, y: 0.045, z: z + dz * e, w: 0.17, h: 0.035, color: "#ffffff", look: "glow" }); }
            let next = through(g, beside(g, place, to), to); if next[0] != beside(g, place, to) { break; } place = next[0]; way = next[1];
        }
    }
    let p = this.spot_now(); let hop = if this.slip > 0.0 { sin(this.slip * 3.1416) * 1.3 } else if this.going && !this.waits && this.won == 0 { abs(sin(part * 6.283)) * 0.1 } else { 0.0 };
    let face = this.face;
    let up = if this.won > 0 { 0.42 } else { 0.03 };
    let map = #{ name: "walker" + this.setup, x: p[0], y: up + hop, z: p[1] + if this.won > 0 { 0.12 } else { 0.0 }, size: 1.1, tilt: if this.won > 0 { 0 } else { -14 }, turn: if this.won > 0 { 0.0 } else { face }, color: "hero", mood: if this.slip > 0.0 { "surprised" } else if this.won > 0 || this.going { "asleep" } else { "sleepy" }, wears: #{ beanie: "#ff6f9f" } };
    if this.safe > 0 && this.slip == 0.0 { map.glow = 0.4 + 0.3 * wave(3.0, 0); }
    solid_goo(map);
    if this.slip == 0.0 { for k in 0..3 { let u = (this.time * 0.5 + k * 0.33) % 1.0; let q = on_view_of(this, p[0] + 0.4 + 0.25 * u, 1.0 + u * 0.9, p[1]); text("z", q.x, q.y, 0.02 + u * 0.026, fade("#ffffff", 1.0 - u)); } }
}
// Blink, over the way that's best
fn draw_guide(place, way, on, i) {
    let g = this.plan; let t = this.t + 1 + i; let got = this.got; let real = through(g, this.to, this.way)[0];
    let k = g.stars.index_of(real); if k >= 0 { got |= 1 << k; }
    let best = -1; let least = 99999;
    for k in 0..2 { let to = beside(g, place, on[k]); let next = through(g, to, on[k]); let has = got; let s = g.stars.index_of(next[0]); if s >= 0 { has |= 1 << s; }
        let far = if next[0] == g.goal && has == this.all_stars() { 0 } else if is_shut(g, place, on[k], t) { this.best_ways[place_in(g, got, t + 1, place, way)] } else if rings(g, place, to, t) { 9000 } else { this.best_ways[place_in(g, has, t + 1, next[0], next[1])] };
        if far >= 0 && far < least { least = far; best = k; } }
    if best < 0 { return; }
    let w = on[best]; let x = place_x(g, place) + [0, 1, 0, -1][w] * 0.95; let z = place_z(g, place) + [-1, 0, 1, 0][w] * 0.95;
    solid_ball(#{ x: x + 0.08 * wave(1.1, 0), y: 0.95 + 0.1 * wave(1.7, 1), z: z, size: 0.34, color: "#d8ff6a", look: "glow" });
    let q = on_view_of(this, x, 0.95, z); ring(q.x - 0.05, q.y - 0.05, 0.1, 0.1, 0.008, "#d8ff6a");
}
