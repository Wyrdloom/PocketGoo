// Daily Path. A small field to cross with the post, in the fewest steps there are. One field a day, the same for everybody,
// and practice fields without end.
//
// `f` is the field: `cells` has a whole number for each square, row by row (0 grass, 1 a bush or a rock, 2 water, 3 ice,
// 4 a mushroom, 5 where the post goes, 10 and up an end of a turtle's way, 30 and up a plank), and `parcels`, `rafts` (the two
// ends of each turtle's way), `start`, `goal`, and `cow` are squares. `at` is how everything stands:
// [your square, parcels taken, planks fallen, turtles at their other end, the cow's square], the first four as bits.
// make_level gives a field that may be no good, so `grow` tries one after another, a little in each frame, until the search
// finds that it can be done in a good number of steps, with every idea in it used. That's also where `f.best` comes from.


fn theme() { #{ button: "#2f7de0", good: "#24965a", star: "#ffc83d", shade: "#1a1540d8", panel: "#fffdf8", path: "hero" } }

fn start(puzzle) {
    let game = #{
        v: 1, screen: "home", mode: "today", day: 0, f: (), at: [], past: [], steps: 0, helped: false, grow: (), diary: new_diary(), results: [],
        level: 0, best_of: [], walk: [], walked: 0.0, next: "", facing: 0.0, done: 0.0, stars: 0, says: "", says_time: 0.0, stuck: false, clock: 0.0,
        moved: false, grab: (), show: [], shown: false, hint: -1, ride: -1, moved_at: 0.0, told: [], talk: [], said: 0, quiet: 0.0, wake: 0.0, home_day: 0
    };
    game.tell("start");
    game
}

/* ---- What a step does ---- */

fn has(bits, i) { ((bits >> i) & 1) == 1 }

fn next_of(q, d) {
    switch d {
        0 => if q < 7 { -1 } else { q - 7 },
        1 => if q % 7 == 6 { -1 } else { q + 1 },
        2 => if q > 48 { -1 } else { q + 7 },
        _ => if q % 7 == 0 { -1 } else { q - 1 }
    }
}
// Where the cow goes when she's nudged: on to grass, and as far as the ice takes her
fn cow_to(q, d) {
    let to = -1; let n = q;
    loop {
        n = next_of(n, d);
        if n < 0 { break; }
        let k = this.f.cells[n];
        if (k != 0 && k != 3) || this.f.parcels.contains(n) { break; }
        to = n;
        if k == 0 { break; }
    }
    to
}
// One step: () when it can't be done, or how everything stands then and the way there, as [square, how], where how is
// 0 for a step, 1 for a ride, and 2 for a bounce
fn step(at, d) {
    let q = at[0]; let got = at[1]; let fell = at[2]; let raft = at[3]; let cow = at[4]; let way = [];
    let on = this.f.cells[q];
    if on >= 30 { fell = fell | (1 << (on - 30)); }
    loop {
        let n = next_of(q, d);
        if n < 0 { break; }
        let k = this.f.cells[n];
        if k == 1 || k == 2 || (k == 5 && got != this.f.all) || (k >= 30 && has(fell, k - 30)) { break; }
        if n == cow {
            if way.len() > 0 { break; }
            let to = this.cow_to(n, d);
            if to < 0 { break; }
            cow = to;
        }
        if k >= 10 && k < 30 {
            let i = k - 10; let side = (raft >> i) & 1;
            if this.f.rafts[i][side] != n { break; }
            raft = raft ^ (1 << i); q = this.f.rafts[i][1 - side];
            way.push([n, 0]); way.push([q, 1]);
            break;
        }
        if k == 4 {
            let over = next_of(n, d); let to = if over < 0 { -1 } else { next_of(over, d) };
            if to < 0 || to == cow { break; }
            k = this.f.cells[to];
            if k == 1 || k == 2 || k == 4 || (k >= 10 && k < 30) || (k == 5 && got != this.f.all) || (k >= 30 && has(fell, k - 30)) { break; }
            way.push([n, 0]); way.push([to, 2]); q = to;
        } else { way.push([n, 0]); q = n; }
        for i in 0..this.f.parcels.len() { if this.f.parcels[i] == q { got = got | (1 << i); } }
        if k != 3 { break; }
    }
    if way.len() == 0 { () } else { [[q, got, fell, raft, cow], way] }
}
// For the search
fn steps_from(at) {
    if at[0] == this.f.goal { return true; }
    let all = [];
    for d in 0..4 { let to = this.step(at, d); if to != () { all.push([d, to[0]]); } }
    all
}

/* ---- Fields ---- */

// The number says what's in it, as bits (1 ice, 2 planks, 4 a turtle, 8 mushrooms, 16 the cow), and 32 more for a long one
fn make(plan) {
    let n = plan.number - 1; let long = n >= 32; let cells = []; for i in 0..56 { cells.push(0); }
    let ideas = []; for i in 0..5 { if has(n, i) { ideas.push(i); } }
    let f = #{ cells: cells, rafts: [], parcels: [], cow: -1, planks: 0, ideas: ideas, long: long, had: 0, best: 0, theme: 0, start: 0, goal: 0, all: 0, ok: false };
    // One or two rivers or hedges from side to side, and a way over them for each idea
    let bars = if ideas.len() > 1 || random(3) == 0 { 2 } else { 1 };
    let mixed = shuffled(ideas);
    for b in 0..bars {
        let mine = []; for i in 0..mixed.len() { if i % bars == b { mine.push(mixed[i]); } }
        let wet = mine.contains(1) || mine.contains(2) || mine.contains(3) || random(3) == 0;
        let base = if bars == 1 { 3 + random(2) } else if b == 0 { 1 + random(2) } else { 5 };
        let row = base; let bar = [];
        for c in 0..7 {
            let list = [row];
            if c > 0 && c < 6 && random(4) == 0 { let to = if row == base { base + if random(2) == 0 { -1 } else { 1 } } else { base }; if to > 0 && to < 7 { list.push(to); row = to; } }
            for r in list { f.cells[r * 7 + c] = if wet { 2 } else { 1 }; }
            bar.push(list);
        }
        let free = [0, 1, 2, 3, 4, 5, 6];
        for idea in mine {
            if idea == 2 {
                // The turtle swims along the longest straight part
                let from = 0; let best = [0, 0, 0]; let r = bar[0][bar[0].len() - 1];
                for c in 1..8 {
                    if c == 7 || !bar[c].contains(r) || f.cells[r * 7 + c] != 2 { if c - from > best[1] - best[0] { best = [from, c, r]; } if c < 7 { from = c; r = bar[c][bar[c].len() - 1]; } }
                }
                if best[1] - best[0] < 4 { return f; }
                let a = best[2] * 7 + best[0]; let z = best[2] * 7 + best[1] - 1;
                if random(2) == 0 { let was = a; a = z; z = was; }
                let code = 10 + f.rafts.len(); f.cells[a] = code; f.cells[z] = code; f.rafts.push([a, z]);
                free = free.filter(|c| c != a % 7 && c != z % 7);
                continue;
            }
            if free.len() < 2 { return f; }
            let c = free[random(free.len())];
            free = free.filter(|k| abs(k - c) > 1);
            switch idea {
                0 => { for k in [c, min(c + 1, 6)] { for r in bar[k] { f.cells[r * 7 + k] = 3; for e in [r - 1, r + 1] { if e > 0 && e < 7 && f.cells[e * 7 + k] == 0 && random(3) > 0 { f.cells[e * 7 + k] = 3; } } } } }
                1 => { for r in bar[c] { f.cells[r * 7 + c] = 30 + f.planks; f.planks += 1; } }
                3 => { if bar[c].len() > 1 { return f; } let r = bar[c][0] + if random(2) == 0 { -1 } else { 1 }; if r < 0 || r > 7 || f.cells[r * 7 + c] != 0 { return f; } f.cells[r * 7 + c] = 4; }
                _ => { if bar[c].len() > 1 { return f; } f.cells[bar[c][0] * 7 + c] = 0; f.cow = bar[c][0] * 7 + c; }
            }
        }
        // Mostly a way around too, which is longer
        if free.len() > 0 && (mine.len() == 0 || random(3) > 0) {
            let far = if random(2) == 0 { free[0] } else { free[free.len() - 1] };
            for r in bar[far] { f.cells[r * 7 + far] = if wet && mine.contains(1) { f.planks += 1; 29 + f.planks } else { 0 }; }
        }
    }
    if ideas.contains(0) {
        // A pond that's frozen over
        let r = random(6) + 1; let c = random(5);
        for y in r..min(r + 2, 7) { for x in c..c + 3 { if f.cells[y * 7 + x] == 0 && random(6) > 0 && f.cow != y * 7 + x { f.cells[y * 7 + x] = 3; } } }
    }
    f.start = 49 + random(7); f.goal = random(7);
    if f.cells[f.start] != 0 || f.cells[f.goal] != 0 { return f; }
    f.cells[f.goal] = 5;
    for i in 0..5 + random(4) { let q = random(56); if f.cells[q] == 0 && q != f.start && q != f.cow { f.cells[q] = 1; } }
    // As many parcels as ideas. With two or more, they lie so that the closest one first is the longer way round
    let many = max(ideas.len(), 1); let best = -99;
    for t in 0..if many == 1 { 8 } else { 40 } {
        let some = [];
        for i in 0..many { let q = random(56); if f.cells[q] == 0 && q != f.cow && q != f.start && !some.contains(q) { some.push(q); } }
        if some.len() < many { continue; }
        let worth = 0;
        if many == 1 { worth = min(apart(some[0], f.start), 4) + min(apart(some[0], f.goal), 3); }
        else {
            let a = some[0]; let b = some[1];
            if apart(f.start, a) >= apart(f.start, b) || apart(a, b) < 3 { continue; }
            worth = apart(f.start, a) + apart(b, f.goal) - apart(f.start, b) - apart(a, f.goal);
            if many == 3 && (apart(some[2], a) < 3 || apart(some[2], b) < 3 || apart(some[2], f.start) <= apart(f.start, a)) { continue; }
        }
        if worth > best { best = worth; f.parcels = some; }
    }
    if f.parcels.len() < many || best < if many == 1 { 6 } else { 2 } { return f; }
    f.all = (1 << many) - 1;
    f.theme = random(4);
    f.ok = true;
    f
}
fn apart(a, b) { abs(a / 7 - b / 7) + abs(a % 7 - b % 7) }
fn first_of(f) { [f.start, 0, 0, 0, f.cow] }

// The ideas in a day's field: two of the five on weekdays and three at the weekend, never the same ones two days running
fn number_of(day) {
    let two = [3, 20, 9, 6, 17, 12, 5, 18, 10, 24]; let three = [7, 25, 14, 19, 28, 11, 21, 26, 13, 22];
    let weekday = (day + 3) % 7;
    if weekday > 4 { 33 + three[(day / 7 * 2 + weekday - 5) % 10] } else { 1 + two[(day / 7 * 5 + weekday) % 10] }
}
// Practice has one idea at a time first, then two, then three
fn number_more(level) {
    if level <= 10 { return 1 + (1 << ((level - 1) % 5)); }
    if level % 3 == 0 && level > 20 { number_of(level / 3 * 7 + 2) } else { number_of(level / 5 * 7 + 4 + level % 5) }
}

// Goes on with a field that's being grown, a little at a time, and is true once there's one
fn grow_on(many) {
    if this.grow == () { return true; }
    let g = this.grow;
    if g.f == () {
        // (Most that are no good are seen to be so at once)
        for i in 0..8 { g.tries += 1; let f = make_level(g.number, g.seed * 1000 + g.tries); if f.ok { g.f = f; break; } }
        if g.f == () { this.grow = g; return false; }
    }
    let kept = this.f; this.f = g.f;
    let name = "field " + g.number + " " + g.seed + " " + g.tries;
    let found = this.search(name, "steps_from", first_of(g.f), many);
    let good = false; let least = [9, 13, 17][g.f.parcels.len() - 1];
    if found.left >= least && found.left <= least + 9 {
        // (After a long look for one with everything, one that only tempts will do, so nobody waits for long)
        good = (g.tries - g.from > 400 || this.uses_all(name)) && this.tempts(name, found.left);
    }
    this.f = kept;
    if good { g.f.best = found.left; g.f.name = name; }
    else if found.done || found.known > 9000 { g.f = (); }
    this.grow = g;
    good
}
// Whether one of the best ways uses all the field's ideas
fn uses_all(name) {
    let at = first_of(this.f); let seen = 0;
    for i in 0..40 {
        if at[0] == this.f.goal { break; }
        let steps = this.search(name, "steps_from", at, 2000).steps;
        if steps.len() == 0 { return false; }
        let to = this.step(at, steps[0][0]);
        for w in to[1] { let k = this.f.cells[w[0]]; seen = seen | if k == 3 { 1 } else if k >= 30 { 2 } else if k >= 10 { 4 } else if k == 4 { 8 } else { 0 }; }
        if to[0][4] != at[4] { seen = seen | 16; }
        at = to[0];
    }
    for i in this.f.ideas { if !has(seen, i) { return false; } }
    true
}
// Whether somebody who always goes to the closest parcel first has two steps more to go, or gets stuck
fn tempts(name, best) {
    if this.f.parcels.len() == 1 { return true; }
    let at = first_of(this.f); let steps = 0;
    for i in 0..4 {
        this.f.had = at[1];
        let part = name + " after " + at[1];
        for n in 0..30 {
            let found = this.search(part, "steps_to_next", at, 4000);
            if found.left < 0 { return true; }
            if found.left == 0 { break; }
            at = found.steps[0][1]; steps += 1;
        }
        if at[0] == this.f.goal { return steps >= best + 2; }
    }
    false
}
fn steps_to_next(at) {
    if at[1] != this.f.had || at[0] == this.f.goal { return true; }
    let all = []; for d in 0..4 { let to = this.step(at, d); if to != () { all.push([d, to[0]]); } } all
}
// `known` in content has how many tries it takes for a few years of days and the first practice fields, so those are there at
// once. (The test how_many_tries_the_fields_take prints them. When `make` changes, print them again.)
fn grow_field(number, seed) {
    let known = content("known"); let list = if seed > 100000 { known.more } else { known.days }; let i = if seed > 100000 { seed - 100001 } else { seed - known.first };
    let from = if i >= 0 && i < list.len() { list[i] - 1 } else { 0 };
    this.grow = #{ number: number, seed: seed, from: from, tries: from, f: () };
}
fn take_field() {
    this.f = this.grow.f; this.grow = ();
    this.reset(); this.helped = false;
}
fn reset() { this.at = first_of(this.f); this.past = []; this.steps = 0; this.walk = []; this.next = ""; this.stuck = false; this.done = 0.0; this.moved = false; this.show = []; this.shown = false; this.hint = -1; this.ride = -1; this.facing = 0.0; this.grab = (); }

fn open_today() {
    if this.mode != "today" || this.day != today() || this.f == () { this.mode = "today"; this.day = today(); this.f = (); this.grow_field(number_of(this.day), this.day); }
    this.screen = "play"; this.meet();
}
fn open_more(level) { this.mode = "more"; this.level = level; this.f = (); this.grow_field(number_more(level), 100000 + level); this.screen = "play"; }
// The first time an idea turns up, somebody says what it does
fn meet() {
    if this.f == () || this.screen != "play" { return; }
    for i in this.f.ideas { let part = ["ice", "planks", "turtle", "mushroom", "cow"][i]; if !this.told.contains(part) { this.tell(part); return; } }
}

/* ---- Walking ---- */

fn move_now(d) {
    this.moved_at = this.clock;
    let to = this.step(this.at, d);
    if to == () {
        let n = next_of(this.at[0], d); this.facing = [180.0, 90.0, 0.0, 270.0][d]; sound("bump");
        if n == this.f.goal { this.say(if this.f.parcels.len() > 1 { "All the parcels first, please!" } else { "The parcel first, please!" }); }
        else if n == this.at[4] { this.say("Posy has no room to go that way."); }
        return true;
    }
    if this.past.len() > 200 { this.past.remove(0); }
    this.past.push(this.at); this.steps += 1; this.moved = true; this.hint = -1;
    let was = this.at; this.at = to[0]; this.facing = [180.0, 90.0, 0.0, 270.0][d];
    this.walk = [[was[0], 0]] + to[1]; this.walked = 0.0; this.ride = -1;
    if this.f.cells[this.at[0]] >= 10 && this.f.cells[this.at[0]] < 30 { this.ride = this.f.cells[this.at[0]] - 10; sound("ride"); }
    else if to[1].some(|w| w[1] == 2) { sound("bounce"); } else if to[1].len() > 1 { sound("slide"); } else { sound("step"); }
    if was[2] != this.at[2] { sound("crack"); }
    if was[1] != this.at[1] { sound("take"); }
    if was[4] != this.at[4] { sound("moo"); this.wake = 1.6; }
    if this.at[0] == this.f.goal && this.show.len() == 0 { this.win(); }
    true
}
// (While one step is still shown, the next one waits its turn)
fn go_to(d) { if this.walk.len() > 0 { this.next += d; if this.next.len() > 2 { this.next = this.next.sub_string(1); } } else { this.move_now(d); } true }
fn pace(how) { if how == 1 { 0.45 } else if how == 2 { 0.32 } else { 0.11 } }
fn walk_on(seconds) {
    if this.walk.len() == 0 { return; }
    this.walked += seconds;
    while this.walk.len() > 1 && this.walked >= pace(this.walk[1][1]) { this.walked -= pace(this.walk[1][1]); this.walk.remove(0); }
    if this.walk.len() == 1 { this.walk = []; this.walked = 0.0; this.ride = -1; if this.next != "" && this.done == 0.0 { let d = parse_int(this.next.sub_string(0, 1)); this.next = this.next.sub_string(1); this.move_now(d); } }
}
fn win() {
    let over = this.steps - this.f.best;
    this.stars = if this.shown { 1 } else if over <= 0 && !this.helped { 3 } else if over <= 2 { 2 } else { 1 };
    this.done = 1.5; this.next = "";
}
fn finish() {
    this.done = 0.0; this.screen = "end";
    if this.mode == "today" {
        this.keep_day(this.day, if this.stars == 3 { 2 } else { 1 });
        let now = [this.day, this.steps, this.stars, this.f.best]; let had = this.result_of(this.day);
        if had == () { this.results.push(now); if this.results.len() > 40 { this.results.remove(0); } }
        else if this.stars > had[2] {
            this.results[this.results.len() - 1] = now;
            let last = this.diary.days.len() - 1; if this.stars == 3 && this.diary.days[last][0] == this.day { this.diary.days[last][1] = 2; }
        }
    } else if this.level == this.best_of.len() + 1 { this.best_of.push(this.stars); }
    else if this.level <= this.best_of.len() { this.best_of[this.level - 1] = max(this.best_of[this.level - 1], this.stars); }
}
fn result_of(day) { for r in this.results { if r[0] == day { return r; } } () }
fn undo_one() {
    if this.past.len() == 0 || this.done > 0.0 { return false; }
    this.at = this.past.pop(); this.steps -= 1; this.walk = []; this.next = ""; this.stuck = false; this.hint = -1; this.ride = -1; sound("back"); true
}
// Asked for help, it shows the next step of a best way from here
fn help() {
    if this.walk.len() > 0 || this.done > 0.0 { return false; }
    let found = this.search(this.f.name, "steps_from", this.at, 3000);
    if found.left < 0 { this.say(if found.done { "No way on from here. Undo a bit!" } else { "Hm, let me think…" }); this.stuck = found.done; return true; }
    this.helped = true; this.hint = found.steps[0][0]; sound("idea");
    this.say(if found.left == 1 { "One more step!" } else { "That way! " + found.left + " more steps." });
    true
}
fn say(words) { this.says = words; this.says_time = 2.6; }
fn best_way() {
    let at = first_of(this.f); let all = [];
    for i in 0..40 { if at[0] == this.f.goal { break; } let steps = this.search(this.f.name, "steps_from", at, 6000).steps; if steps.len() == 0 { break; } all.push(steps[0][0]); at = steps[0][1]; }
    all
}

fn on_frame(seconds) {
    this.clock += seconds;
    if this.home_day != today() { this.home_day = today(); }
    if this.grow != () { if this.grow_on(250) { this.take_field(); this.meet(); } return true; }
    // (The first screen shows today's field, so it grows while the story is told)
    if this.screen == "home" && today() > 0 && (this.f == () || (this.mode == "today" && this.day != today())) { this.mode = "today"; this.day = today(); this.grow_field(number_of(this.day), this.day); return true; }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.wake > 0.0 { this.wake -= seconds; }
    if this.screen != "play" { return true; }
    this.walk_on(seconds);
    if this.done > 0.0 {
        let was = this.done; this.done -= seconds;
        if was > 1.0 && this.done <= 1.0 { sound("win"); fireworks(["star", "hero", "good", "pink"], 0.5); }
        if this.done <= 0.0 { this.finish(); }
        return true;
    }
    if this.show.len() > 0 {
        if this.walk.len() == 0 { this.quiet += seconds; if this.quiet > 0.28 { this.quiet = 0.0; let d = this.show.remove(0); this.move_now(d); if this.show.len() == 0 { this.done = 1.5; } } }
        return true;
    }
    // Says so when there's no way on any more, once it's sure
    if this.moved && !this.stuck && this.walk.len() == 0 { let found = this.search(this.f.name, "steps_from", this.at, 60); if found.done && found.left < 0 { this.stuck = true; sound("no"); } }
    true
}

/* ---- Pressing ---- */

fn on_words() { if this.mode == "more" { "Next field" } else { "Practice" } }
fn end_buttons() { if this.stars == 3 { [["on", this.on_words()], ["home", "Home"]] } else { [["again", "Try again"], ["way", "Best way"]] } }
// (A third button has a row of its own, so its words are large enough to read)
fn end_spots() { let all = card_spots(this.end_buttons()); if this.stars < 3 { all.push(#{ id: "on", x: 0.12, y: card_top() + 0.75, w: 0.76, h: 0.125, label: this.on_words() }); } all }
// On a phone held sideways: the field, and beside it the day over the buttons
fn sideways() { if this.screen != "play" || this.talking() || this.f == () { () } else { [[0.0, 0.165, 1.0, 1.08], [0.02, 0.02, 0.96, 0.14], [0.02, 1.247, 0.96, 0.235]] } }
fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.screen == "home" { return [#{ id: "today", x: 0.05, y: 1.19, w: 0.9, h: 0.15, label: "Today's field" }, #{ id: "more", x: 0.05, y: 1.36, w: 0.9, h: 0.11, label: "Practice fields" }]; }
    let back = #{ id: "home", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Back" };
    if this.screen == "end" { return this.end_spots(); }
    if this.done > 0.0 || this.f == () || this.show.len() > 0 { return [back]; }
    [back, #{ id: "undo", x: 0.04, y: h - 0.16, w: 0.29, h: 0.125, label: "Take a step back" }, #{ id: "again", x: 0.355, y: h - 0.16, w: 0.29, h: 0.125, label: "Start this field again" }, #{ id: "help", x: 0.67, y: h - 0.16, w: 0.29, h: 0.125, label: "Show the next step" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { this.meet(); return "keep"; }
    switch id {
        "today" => { sound("tap"); if this.result_of(today()) != () && this.f != () && this.mode == "today" && this.done == 0.0 { this.reset(); } this.open_today(); }
        "more" => { sound("tap"); this.open_more(this.best_of.len() + 1); }
        "on" => { sound("tap"); this.open_more(if this.mode == "more" && this.level < this.best_of.len() { this.level + 1 } else { this.best_of.len() + 1 }); }
        "home" => { sound("tap"); if this.done > 0.0 && !this.shown { this.finish(); } this.reset_show(); this.screen = "home"; }
        "again" => { sound("back"); let shown = this.shown; this.reset(); this.shown = shown; this.screen = "play"; }
        "way" => { sound("tap"); let way = this.best_way(); this.reset(); this.shown = true; this.helped = true; this.show = way; this.screen = "play"; }
        "undo" => { return if this.undo_one() { "keep" } else { false }; }
        "help" => { return if this.help() { "keep" } else { false }; }
        _ => { return false; }
    }
    "fresh"
}
fn reset_show() { if this.show.len() > 0 || this.done > 0.0 { let shown = this.shown; this.reset(); this.shown = shown; } }
fn free() { this.screen == "play" && this.f != () && this.done == 0.0 && this.show.len() == 0 && !this.talking() }
fn on_press(x, y) { if !this.free() { return false; } this.grab = [x, y, 0]; true }
// A finger that slides takes a step each time it's gone far enough, so a long slide walks on
fn on_move(x, y) {
    if !this.free() || this.grab == () { return false; }
    let dx = x - this.grab[0]; let dy = y - this.grab[1];
    if max(abs(dx), abs(dy)) < if this.grab[2] == 0 { 0.055 } else { 0.115 } { return false; }
    this.grab = [x, y, 1];
    this.go_to(if abs(dx) > abs(dy) { if dx > 0.0 { 1 } else { 3 } } else if dy > 0.0 { 2 } else { 0 })
}
fn on_release(x, y) {
    let g = this.grab; this.grab = ();
    if g == () || g[2] == 1 || !this.free() { return false; }
    // A tap: one step to that side of the goo
    this.look(); let p = on_ground(x, y, 0.1); if p == () { return false; }
    let dx = p.x - x_of(this.at[0]); let dz = p.z - z_of(this.at[0]);
    if max(abs(dx), abs(dz)) < 0.45 { return false; }
    this.go_to(if abs(dx) > abs(dz) { if dx > 0.0 { 1 } else { 3 } } else if dz > 0.0 { 2 } else { 0 })
}
fn on_key(key) {
    if this.talk_key(key) { this.meet(); return true; }
    if this.talking() { return false; }
    if this.screen == "end" { return if key == "Escape" { this.on_spot("home") } else { false }; }
    if this.screen != "play" { return false; }
    if key == "Escape" || key == "m" { return this.on_spot("home"); }
    if !this.free() { return false; }
    let d = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"].index_of(key);
    if d < 0 { d = ["w", "d", "s", "a"].index_of(key); }
    if d >= 0 { return this.go_to(d); }
    switch key { "z" | "Backspace" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("help"), _ => false }
}
fn status() {
    if this.screen != "play" || this.f == () { return ""; }
    if this.stuck { return "There's no way on from here. Undo a step."; }
    "Step " + this.steps + ". " + this.left_words()
}
fn left_words() { let n = 0; for i in 0..this.f.parcels.len() { if !has(this.at[1], i) { n += 1; } } if n == 0 { "Bring it to " + friend(this.f).name + "." } else if n == 1 { "One parcel to fetch." } else { ["", "", "Two", "Three"][n] + " parcels to fetch." } }
fn today_over() { this.screen == "end" && this.mode == "today" && this.day == today() }
fn share() {
    if this.screen != "end" || this.mode != "today" { return ""; }
    let r = this.result_of(this.day); if r == () { return ""; }
    let over = r[1] - r[3]; let stars = ""; for i in 0..r[2] { stars += "⭐"; }
    "Daily Path, " + date_of(this.day).name + "\n" + stars + if over <= 0 { " The best way there is!" } else { " " + over + (if over == 1 { " step" } else { " steps" }) + " over the best" } + "\n🔥 " + this.streak_words()
}
fn finished() { false }

/* ---- What a demo does: practice fields far from the ones the player gets next, each by a best way ---- */
fn watch_start() { this.hush(); this.told = ["start", "ice", "planks", "turtle", "mushroom", "cow"]; let many = content("known").more.len(); this.open_more(many / 2 + random(many / 2)); }
fn next_press() {
    if this.screen == "end" { if this.shown { return "next"; } this.shown = true; return ["wait", 3.0]; }
    if !this.free() || this.walk.len() > 0 { return (); }
    let found = this.search(this.f.name, "steps_from", this.at, 1500);
    if found.left < 0 { return if found.done { "next" } else { () }; }
    let d = found.steps[0][0]; let first = this.steps == 0 && this.hint < 0;
    this.hint = d;
    if first { return ["wait", 1.8]; }
    this.look(); let p = on_screen(x_of(this.at[0]), 0.1, z_of(this.at[0]));
    // (Clear of the buttons below, where a slide would press them)
    p.x = limit(p.x, 0.12, 0.88); p.y = min(p.y, view_height() - 0.28);
    #{ act: ["pull", p.x, p.y, p.x + [0.0, 0.09, 0.0, -0.09][d], p.y + [-0.09, 0.0, 0.09, 0.0][d]], aim: 0.35, rest: 0.1 }
}

/* ---- Drawing ---- */

fn x_of(q) { (q % 7) - 3.0 }
fn z_of(q) { (q / 7) - 3.5 }
fn friend(f) { let all = content("friends"); all[(f.start * 5 + f.goal * 3 + f.best + f.theme) % all.len()] }
fn look() {
    if this.screen == "home" { camera(0, 12.4, 12.2, 0, 0, -0.2, 34); }
    else { camera_in(0, 0.165, [0.0, 12.3, 8.2], [0.0, 0.0, 0.45], 34.0); }
}
fn small_models(t) {
    if model("bush " + t.name) {
        let look = if t.name == "blossom" { "plain" } else { "grass" };
        if t.name == "snow" { solid_ball(#{ y: 0.2, w: 0.78, h: 0.6, d: 0.74, color: "#8aa0b8", look: "rock" }); solid_ball(#{ y: 0.42, w: 0.6, h: 0.26, d: 0.56, color: "#ffffff" }); }
        else {
            for i in 0..5 { let a = i * 1.257; solid_ball(#{ x: sin(a) * 0.2, y: 0.22, z: cos(a) * 0.2, size: 0.46, color: mix(t.bush, "#ffffff", (i % 2) * 0.1), look: look }); }
            solid_ball(#{ y: 0.42, size: 0.5, color: mix(t.bush, "#ffffff", 0.14), look: look });
            for i in 0..5 { let a = i * 2.4; solid_ball(#{ x: sin(a) * 0.3, y: 0.42 + (i % 2) * 0.14, z: cos(a) * 0.3, size: 0.11, color: t.flowers[i % 3] }); }
        }
        end_model();
    }
    if model("rock") { solid_ball(#{ y: 0.16, w: 0.8, h: 0.62, d: 0.7, color: "#9a94a8", look: "rock" }); solid_ball(#{ x: 0.24, y: 0.08, z: 0.22, w: 0.36, h: 0.3, d: 0.34, color: "#aaa4b8", look: "rock" }); end_model(); }
    if model("mushroom") {
        solid_can(#{ y: 0.16, w: 0.3, h: 0.36, top: 0.8, round: 0.05, color: "#fff4e2" });
        solid_ball(#{ y: 0.36, w: 0.86, h: 0.42, d: 0.86, color: "#ff5f6e" });
        for i in 0..5 { let a = i * 1.257; solid_ball(#{ x: sin(a) * 0.27, y: 0.485, z: cos(a) * 0.27, w: 0.15, h: 0.09, d: 0.15, color: "#ffffff" }); } solid_ball(#{ y: 0.56, w: 0.18, h: 0.08, d: 0.18, color: "#ffffff" });
        end_model();
    }
    if model("parcel") { solid_block(#{ y: 0.21, w: 0.44, h: 0.4, d: 0.44, round: 0.05, color: "#ff8fb4" }); solid_block(#{ y: 0.21, w: 0.46, h: 0.42, d: 0.11, round: 0.03, color: "star" }); solid_block(#{ y: 0.21, w: 0.11, h: 0.42, d: 0.46, round: 0.03, color: "star" }); for s in [-1, 1] { solid_ball(#{ x: s * 0.1, y: 0.47, w: 0.2, h: 0.13, d: 0.12, roll: s * 25, color: "star" }); } end_model(); }
    if model("plank") { for i in 0..4 { solid_block(#{ x: 0, y: -0.02 + (i % 2) * 0.012, z: -0.36 + i * 0.24, w: 0.84, h: 0.08, d: 0.2, turn: [2, -3, 1, -2][i], round: 0.03, color: ["#e89a5a", "#d98a4c"][i % 2], look: "wood" }); } for s in [-1, 1] { solid_block(#{ x: s * 0.3, y: -0.08, w: 0.07, h: 0.07, d: 1.0, round: 0.02, color: "#9a5f34", look: "wood" }); } end_model(); }
    if model("turtle") {
        solid_ball(#{ y: 0.02, w: 0.88, h: 0.42, d: 0.92, color: "#3fa88a" }); solid_can(#{ y: 0.19, w: 0.6, h: 0.1, top: 0.85, round: 0.04, color: "#58c9a6" });
        for i in 0..6 { let a = i * 1.047; solid_ball(#{ x: sin(a) * 0.34, y: 0.12, z: cos(a) * 0.35, w: 0.2, h: 0.12, d: 0.2, color: "#2f8a70" }); }
        for s in [-1, 1] { for e in [-1, 1] { solid_ball(#{ x: s * 0.4, y: -0.06, z: e * 0.28, w: 0.3, h: 0.1, d: 0.2, turn: s * e * -25, color: "#a8e06a" }); } }
        end_model();
    }
}
fn draw_field() {
    let t = content("themes")[this.f.theme];
    sky(t.sky[0], t.sky[1]); haze(t.sky[1], 30, 70); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    small_models(t);
    let name = this.f.name;
    if model("around " + t.name) {
        solid_block(#{ x: 0, y: -1.3, z: 0, w: 90, h: 1, d: 90, color: t.ground, look: t.ground_look });
        // A bank all around, with trees
        for i in 0..46 {
            let a = i * 2.399; let r = 6.4 + luck(i * 3 + 1) * 11.0; let x = sin(a) * r * 1.1; let z = cos(a) * r - 1.0;
            if (abs(x) < 4.6 && abs(z) < 5.2) || z > 6.0 { continue; }
            let s = 0.8 + luck(i + 9) * 0.6;
            if i % 5 == 4 { solid_ball(#{ x: x, y: -0.8, z: z, w: s * 1.5, h: s, d: s * 1.2, color: "#9a94a8", look: "rock" }); }
            else { solid_tree(#{ x: x, y: -0.85, z: z, w: s * 1.9, h: s * 2.7, color: t.leaf, trunk: "#9a6a48", seed: i + 1, kind: if t.name == "snow" { "pine" } else { "leafy" } }); }
        }
        for i in 0..36 { let s = if i % 2 == 0 { -1 } else { 1 }; let x = s * (4.1 + luck(i) * 1.6); let z = -5.5 + i * 0.33; solid_ball(#{ x: x, y: -0.72, z: z, size: 0.16 + luck(i + 5) * 0.12, color: t.flowers[i % 3] }); }
        end_model();
    }
    solid_model("around " + t.name, #{});
    if model(name) {
        // (Grass stands above the water, one block a square, in two shades so steps can be counted)
        for q in 0..56 {
            let k = this.f.cells[q]; let x = x_of(q); let z = z_of(q); let odd = (q / 7 + q % 7) % 2 == 1;
            if k == 2 || k >= 10 { continue; }
            if k == 3 { solid_block(#{ x: x, y: -0.36, z: z, w: 1.0, h: 0.6, d: 1.0, round: 0.04, color: if odd { "#a5dff8" } else { "#8ed3f3" } }); solid_block(#{ x: x - 0.12, y: -0.055, z: z - 0.1, w: 0.5, h: 0.012, d: 0.05, turn: 35, color: "#ffffff" }); solid_block(#{ x: x + 0.15, y: -0.055, z: z + 0.16, w: 0.3, h: 0.012, d: 0.04, turn: 35, color: "#ffffff" }); continue; }
            solid_block(#{ x: x, y: -0.34, z: z, w: 1.0, h: 0.68, d: 1.0, round: 0.07, color: t.grass[if odd { 1 } else { 0 }], look: t.grass_look });
            if k == 1 { solid_model(if q % 3 == 0 { "rock" } else { "bush " + t.name }, #{ x: x, y: 0, z: z, turn: q * 47 }); }
            else if k == 4 { solid_model("mushroom", #{ x: x, y: 0, z: z }); }
            else if k == 5 { solid_can(#{ x: x, y: 0.02, z: z, w: 0.96, h: 0.08, round: 0.03, color: "#ffffff" }); solid_can(#{ x: x, y: 0.05, z: z, w: 0.8, h: 0.06, round: 0.02, color: "#ff8fb4" }); }
        }
        solid_can(#{ x: x_of(this.f.start), y: 0.005, z: z_of(this.f.start), w: 0.8, h: 0.05, round: 0.02, color: "#ffffff" }); solid_can(#{ x: x_of(this.f.start), y: 0.02, z: z_of(this.f.start), w: 0.66, h: 0.05, round: 0.02, color: "hero" });
        // Posts to moor at, at both ends of a turtle's way
        for r in this.f.rafts { for q in r { solid_can(#{ x: x_of(q) + if q == min(r[0], r[1]) { -0.42 } else { 0.42 }, y: -0.1, z: z_of(q) - 0.42, w: 0.13, h: 0.7, round: 0.04, color: "#ff8f4a" }); solid_ball(#{ x: x_of(q) + if q == min(r[0], r[1]) { -0.42 } else { 0.42 }, y: 0.28, z: z_of(q) - 0.42, size: 0.2, color: "#ffffff" }); } }
        // The edge of the field
        for s in [-1, 1] { solid_block(#{ x: s * 3.62, y: -0.42, z: 0, w: 0.24, h: 0.76, d: 8.48, round: 0.08, color: t.edge, look: t.edge_look }); solid_block(#{ x: 0, y: -0.42, z: s * 4.12, w: 7.48, h: 0.76, d: 0.24, round: 0.08, color: t.edge, look: t.edge_look }); }
        end_model();
    }
    solid_model(name, #{});
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 7.1, h: 0.44, d: 8.1, color: "#2f9fe0", look: "water", flow: this.clock * 0.35 });
    // What moves
    let now = this.at; let old = if this.past.len() > 0 && this.walk.len() > 0 { this.past[this.past.len() - 1] } else { now };
    for q in 0..56 {
        let k = this.f.cells[q]; if k < 30 { continue; }
        let gone = has(now[2], k - 30); let down = glide("plank" + k, if gone { 1.0 } else { 0.0 });
        if down < 0.95 { solid_model("plank", #{ x: x_of(q), y: -0.05 - down * 0.7, z: z_of(q), roll: down * 30.0 }); }
    }
    for i in 0..this.f.parcels.len() { if !has(old[1], i) || !has(now[1], i) { let q = this.f.parcels[i]; solid_model("parcel", #{ x: x_of(q), y: 0.04 + abs(wave(2.0, i)) * 0.09, z: z_of(q), turn: this.clock * 40.0, size: 1.15 }); } }
    let me = this.my_place();
    for i in 0..this.f.rafts.len() {
        let side = (now[3] >> i) & 1; let q = this.f.rafts[i][side]; let x = x_of(q); let z = z_of(q);
        if this.ride == i && this.walk.len() > 0 { if this.walk[1][1] == 1 { x = me[0]; } else { x = x_of(this.f.rafts[i][1 - side]); } }
        let east = this.f.rafts[i][1 - side] % 7 > q % 7; let turn = if this.ride == i { !east } else { east };
        solid_model("turtle", #{ x: x, y: -0.22 + wave(1.2, i) * 0.02, z: z });
        solid_goo(#{ name: "turtle" + i, x: x + if turn { 0.44 } else { -0.44 }, y: -0.24 + wave(1.2, i) * 0.02, z: z + 0.1, size: 0.36, color: "#a8e06a", turn: if turn { 35 } else { -35 }, mood: if this.ride == i { "joy" } else { "happy" } });
    }
    if this.f.cow >= 0 {
        let q = now[4]; let x = glide("cow x", x_of(q)); let z = glide("cow z", z_of(q));
        solid_goo(#{ name: "cow", x: x, y: 0.02, z: z, size: 0.98, color: "cow", marks: "patches", mark: "#ffffff", wears: ["horns"], turn: 12, mood: if this.wake > 0.0 { "surprised" } else { "asleep" } });
        if this.wake <= 0.0 && !this.talking() { let p = on_screen(x + 0.4, 1.0, z); let up = (this.clock * 0.4) % 1.0; text("z", p.x + up * 0.02, p.y - up * 0.045, 0.034 + up * 0.012, fade("#ffffff", 1.0 - up * 0.8)); }
    }
    let who = friend(this.f); let glad = now[0] == this.f.goal;
    let gx = x_of(this.f.goal); let gz = z_of(this.f.goal);
    // (Moves aside when the post comes)
    solid_goo(#{ name: "friend", x: gx + glide("aside", if glad { if gx > 0 { -0.75 } else { 0.75 } } else { 0.0 }), y: 0.07, z: gz - 0.05, size: 0.82, color: who.color, wears: who.wears, eyes: who.eyes, mood: if glad { "joy" } else if now[1] == this.f.all { "happy" } else { "surprised" }, look_x: limit((me[0] - gx) / 4.0, -1.0, 1.0), look_y: 0.5 });
    let size = 0.8;
    solid_goo(#{ name: "you", x: me[0], y: me[1], z: me[2], size: size, color: "hero", wears: ["scarf"], turn: turning(if this.clock - this.moved_at > 1.1 { 0.0 } else { this.facing }), mood: if this.stuck { "worried" } else if glad { "joy" } else { "happy" } });
    // The post rides on top
    let n = 0; for i in 0..this.f.parcels.len() { if has(old[1], i) && has(now[1], i) { solid_model("parcel", #{ x: me[0], y: me[1] + size * 0.92 + n * 0.3, z: me[2], size: 0.85, turn: this.facing }); n += 1; } }
    if this.hint >= 0 && this.walk.len() == 0 {
        let d = this.hint; let far = 0.75 + wave(5.0, 0) * 0.08; let x = me[0] + [0, 1, 0, -1][d] * far; let z = me[2] + [-1, 0, 1, 0][d] * far;
        let a = on_screen(me[0], 0.35, me[2]); let b = on_screen(x + [0, 1, 0, -1][d] * 0.2, 0.35, z + [-1, 0, 1, 0][d] * 0.2);
        plain_oval(b.x - 0.052, b.y - 0.052, 0.104, 0.104, paint("shade")); plain_sign("arrow", b.x - 0.034, b.y - 0.034, 0.068, 0.068, "star", [-90, 0, 90, 180][d]);
    }
}
// (Turns the short way around)
fn turning(to) { let a = glide("face x", sin(to / 57.2958)); let b = glide("face z", cos(to / 57.2958)); if abs(a) + abs(b) < 0.05 { to } else { atan(a, b) * 57.2958 } }
// Where you are now, partway through a step
fn my_place() {
    if this.walk.len() < 2 { let q = this.at[0]; return [x_of(q), this.high(q), z_of(q)]; }
    let a = this.walk[0][0]; let b = this.walk[1][0]; let how = this.walk[1][1]; let part = min(this.walked / pace(how), 1.0);
    let hop = if how == 2 { sin(part * 3.1416) * 1.2 } else if how == 1 || this.f.cells[b] == 3 { 0.0 } else { sin(part * 3.1416) * 0.16 };
    [x_of(a) + (x_of(b) - x_of(a)) * part, this.high(a) + (this.high(b) - this.high(a)) * part + hop, z_of(a) + (z_of(b) - z_of(a)) * part]
}
fn high(q) { let k = this.f.cells[q]; if k == 3 { -0.05 } else if k == 4 { 0.5 } else if k >= 30 { 0.02 } else if k >= 10 { 0.0 } else { 0.01 } }

fn draw() {
    if this.f == () { this.draw_growing(); this.draw_talk(); return; }
    this.look(); this.draw_field();
    if this.talking() { this.draw_talk(); return; }
    switch this.screen { "home" => this.draw_home(), "end" => this.draw_end(), _ => this.draw_play() }
}
fn draw_growing() {
    camera(0, 3.2, 9, 0, 0.9, 0, 32);
    let t = content("themes")[0]; sky(t.sky[0], t.sky[1]); haze(t.sky[1], 20, 60); sunlight(t.sun[0], t.sun[1], t.sun[2], t.sun[3]);
    solid_block(#{ x: 0, y: -0.5, z: -10, w: 60, h: 1, d: 60, color: t.ground, look: "grass" });
    for i in 0..9 { solid_tree(#{ x: -7.0 + i * 1.8, y: 0, z: -5.0 - luck(i) * 4.0, w: 2.2, h: 3.4, color: t.leaf, trunk: "#9a6a48", seed: i + 1 }); }
    small_models(t);
    solid_goo(#{ name: "you", x: 0, y: 0, z: 0, size: 1.5, color: "hero", wears: ["scarf"], mood: "happy" }); solid_model("parcel", #{ x: 1.4, y: 0, z: 0.2, size: 1.8, turn: 25 });
    if !this.talking() && this.clock > 0.4 { hint("The field is getting ready…", 1.2); }
}
fn draw_top(words) { rect(0.03, 0.03, 0.12, 0.12, 0.04, paint("shade")); plain_sign("arrow", 0.058, 0.058, 0.064, 0.064, "light", 180); rect(0.17, 0.03, 0.8, 0.12, 0.045, paint("shade")); }
fn draw_play() {
    let h = view_height();
    draw_top("");
    text_left(if this.mode == "today" { date_of(this.day).name } else { "Practice " + this.level }, 0.205, 0.067, 0.038, "star");
    text_left(if this.show.len() > 0 || this.shown && this.done > 0.0 { "This is a best way" } else { this.left_words() }, 0.205, 0.115, fits(this.left_words(), 0.5, 0.044), "light");
    text("" + this.steps, 0.88, 0.08, 0.085, "light"); text(if this.steps == 1 { "step" } else { "steps" }, 0.88, 0.128, 0.03, "light");
    if this.done > 0.0 || this.show.len() > 0 { return; }
    for s in this.spots() {
        switch s.id { "undo" => draw_button(s, "Undo", if this.stuck { paint("button") } else { "#4a4270" }, this.past.len() > 0), "again" => draw_button(s, "Again", "#4a4270", this.steps > 0), "help" => draw_button(s, "Help", if this.stuck { "#4a4270" } else { paint("button") }, true), _ => {} }
    }
    if this.stuck { hint("No way on from here. Undo a bit!", h - 0.215); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.215); }
    else if this.steps == 0 { hint(if this.mode == "more" && this.level > 2 { "What's the shortest way?" } else { "Slide a finger to walk" }, h - 0.215); }
}
fn draw_home() {
    this.draw_streak(0.03, "hero");
    let r = this.result_of(today());
    for s in this.spots() {
        if s.id == "today" { draw_today(s, if r != () { "Walk today's again" } else if this.steps > 0 && this.mode == "today" { "Go on with today's" } else { "Today's field" }, r != ()); }
        else { draw_button(s, "Practice, field " + (this.best_of.len() + 1), "#6d5bd0", true); }
    }
}
fn draw_end() {
    let over = this.steps - this.f.best;
    let who = friend(this.f);
    let says = counted(this.steps, "step") + ". " + if over <= 0 { if this.stars == 3 { "Nobody can do it in fewer!" } else { "That's a best way, with a hint." } } else { "The best is " + this.f.best + "." };
    draw_card(#{ title: if this.stars == 3 { "The best way!" } else if over > 0 && over < 3 { "So close!" } else { "Delivered!" }, good: true, stars: this.stars, says: says, goo: who.color, wears: who.wears, mood: "joy" }, this.end_buttons());
    for b in this.end_spots() { if b.id == "on" && this.stars < 3 { draw_button(b, this.on_words(), "#6d5bd0", true); } }
}
