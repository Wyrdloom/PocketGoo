// Time Twin. A room is rows of letters: # wall, @ where everyone begins, X the way out, a to c buttons and A to C their doors,
// k a key and K its lock, t a lever with T doors that open and U doors that shut when it's on, N and M doors that open and shut
// when the bell rings (after `bell` steps), and a comma for thin floor that falls behind whoever crosses it. `selves` is how
// many of you there can be, `sand` how many steps each run may take, and `ways` a way out: the steps of each run (u, r, d, l,
// or a dot to wait). `par` is how many steps the last run needs.
//
// `runs` has the steps of every run so far, the last of them yours, and all else follows from them. A twin does the steps of
// its run again, and waits at whatever is shut. While you can still go back, you may walk through shut doors: those are
// promises, for the next run to keep.
//
// How things stand is a list, `at`: the step, bits (1 the key, 2 the lever, and then each thin floor that's gone), and for
// each of you the square and how much of its run is done. The rules at the end of this script have `hall` as `this`.

fn theme() { #{ button: "#7a4fe0", good: "#2f9e55", star: "#ffc83d", path: "#fff1b8", panel: "#fffffff4" } }
fn journey() { let pages = []; for l in content("lands") { pages.push(l.name); } #{ pages: pages, each: 10, names: "levels", called: "Room", wild: "Lost hour", more: "Lost hours", daily: false } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, time: 0.0, setup: 0,
        plan: #{}, land: 0, hall: #{}, runs: [""], film: [], owed: [], queue: [], wait: 0.0, held: 0.0, back: (), back_at: 0.0,
        hints: 0, won: 0, end: 0.0, bump: (), known: [], state: "new", seek: (), asked: false, tip: "", says: "", says_time: 0.0, press: ()
    };
    game.trek.screen = "map";
    game.load(first_level());
    game.tell("start");
    game
}

/* ---- Rooms ---- */

// A made room: one that was worked out beforehand, seen from another side each time it comes round again
fn make(plan) {
    let all = content("hours"); let n = plan.number - trek_last() - 1;
    if n < 0 { n = plan.number; }
    let round = n / all.len();
    let room = all[n % all.len()];
    room.land = (n + round) % 4;
    for i in 0..round % 4 { room = turned(room); }
    if (round / 4) % 2 == 1 { room = mirrored(room); }
    let words = content("words");
    room.name = "The " + words[0][(n * 7 + round) % words[0].len()] + " " + words[1][(n * 5 + n / 9) % words[1].len()];
    room
}
fn mirrored(room) {
    let rows = []; for row in room.rows { let line = ""; for letter in row.split("") { line = letter + line; } rows.push(line); }
    room.rows = rows;
    room.ways = with_ways(room.ways, #{ r: "l", l: "r" });
    room
}
// A quarter turn to the right
fn turned(room) {
    let rows = []; let high = room.rows.len();
    for c in 0..room.rows[0].len() { let line = ""; for r in 0..high { line += room.rows[high - 1 - r].sub_string(c, 1); } rows.push(line); }
    room.rows = rows;
    room.ways = with_ways(room.ways, #{ u: "r", r: "d", d: "l", l: "u" });
    room
}
fn with_ways(ways, other) { let all = []; for way in ways { let line = ""; for step in way.split("") { line += other[step] ?? step; } all.push(line); } all }

fn load(n) {
    let plan = if n <= trek_last() { content("levels")[n - 1] } else { make_level(n) };
    plan.selves = plan.selves ?? 2; plan.sand = plan.sand ?? 0; plan.bell = plan.bell ?? 0;
    this.plan = plan;
    this.land = plan.land ?? trek_page(n);
    this.hall = hall_of(plan);
    this.setup += 1;
    this.known = plan.ways;
    this.runs = [""]; this.hints = 0; this.won = 0; this.end = 0.0; this.back = ();
    this.settle();
}
// Works out how things stand from the runs
fn settle() {
    let film = this.film_of(this.runs);
    this.film = film[0]; this.owed = film[1];
    this.queue = []; this.wait = 0.0; this.bump = ();
    this.unsure();
}
fn unsure() { this.state = "new"; this.seek = (); this.asked = false; this.tip = ""; }

fn runs_left(runs) { this.plan.selves - runs.len() }
// Every moment of the last of some runs, and the doors that were walked through while shut: [square, step]
fn film_of(runs) {
    let hall = this.hall; let n = runs.len();
    let recs = []; for i in 0..n - 1 { recs.push(steps_of(runs[i])); }
    recs.push(());
    hall.recs = recs; hall.dream = this.runs_left(runs) > 0;
    let at = hall.first(); let film = [at]; let owed = [];
    for step in steps_of(runs[n - 1]) {
        let was = at;
        at = hall.tick(at, step);
        let q = at[at.len() - 2];
        if q != was[was.len() - 2] && hall.shut(was, q) { owed.push([q, film.len()]); }
        film.push(at);
    }
    [film, owed]
}
fn steps_of(run) { let all = []; for letter in run.split("") { if letter != "" { all.push("urdl.".index_of(letter)); } } all }

fn now() { this.film[this.film.len() - 1] }
fn me() { let at = this.now(); at[at.len() - 2] }
fn steps() { this.film.len() - 1 }
fn ended() { this.plan.sand > 0 && this.steps() >= this.plan.sand }

/* ---- Steps ---- */

// One step of yours, or a moment's wait, and everybody else goes on too
fn go_way(way) {
    if this.won > 0 || this.back != () { return false; }
    let at = this.now(); let hall = this.hall; let me = this.me();
    if this.ended() { this.say("The sand has run out."); sound("no"); this.queue = []; return true; }
    if way < 4 {
        let q = hall.nb[me][way];
        if q < 0 { this.bump = [way, 0.16]; sound("no"); this.queue = []; return true; }
        if hall.shut(at, q) {
            if this.runs_left(this.runs) == 0 || hall.gone(at, q) {
                this.bump = [way, 0.16]; sound("no"); this.queue = [];
                this.say(if hall.gone(at, q) { "The floor fell in there." } else { "It's shut. A twin has to open it." });
                return true;
            }
            this.owed.push([q, this.steps()]);
            sound("promise");
            if this.trek.level < 6 { this.say("A promise! Make it true in the next run."); }
        }
    }
    let runs = this.runs; let letter = "urdl.".sub_string(way, 1); runs[runs.len() - 1] += letter;
    this.runs = runs;
    let recs = []; for i in 0..runs.len() - 1 { recs.push(steps_of(runs[i])); } recs.push(());
    hall.recs = recs; hall.dream = this.runs_left(runs) > 0;
    let next = hall.tick(at, way);
    this.film.push(next);
    this.hear(at, next);
    // (Still on the way that's known, so there's nothing to look for)
    let was = this.state;
    this.unsure();
    if was == "lost" { this.state = "seek"; this.seek = this.less(this.runs); }
    if next[next.len() - 2] == hall.exit && this.owed.len() == 0 {
        this.won = riddle_stars(this.steps() + this.hints, this.plan.par);
        this.end = 0.9; this.queue = [];
    }
    else if next[next.len() - 2] == hall.exit { this.say("Rewind now, and keep your promise."); }
    else if this.ended() { this.queue = []; this.say(if this.runs_left(this.runs) > 0 { "The sand has run out. Rewind!" } else { "The sand has run out." }); }
    true
}
// What a step sounds like
fn hear(was, now) {
    let hall = this.hall;
    if was[1] != now[1] { let diff = was[1] ^ now[1]; sound(if (diff & 1) != 0 { "key" } else if (diff & 2) != 0 { "lever" } else { "fall" }); }
    if this.plan.bell > 0 && now[0] == this.plan.bell { sound("bell"); }
    let more = false; let less = false;
    for i in 0..hall.kind.len() { let k = hall.kind[i]; if k > 0 && k < 9 { let a = hall.shut(was, i); let b = hall.shut(now, i); if a && !b { more = true; } if b && !a { less = true; } } }
    if more { sound("open"); } else if less { sound("close"); } else { sound(if this.steps() % 2 == 0 { "step" } else { "step2" }); }
}
fn say(words) { this.says = words; this.says_time = 2.6; }

fn rewind() {
    if this.won > 0 || this.back != () || this.steps() == 0 { return false; }
    this.queue = [];
    if this.runs_left(this.runs) == 0 { this.say("All your twins are here already."); sound("no"); return true; }
    let on = this.state == "way" && this.tip == "rewind";
    this.back = this.film; this.back_at = this.film.len() - 1.0;
    this.runs.push("");
    sound("rewind");
    let film = this.film_of(this.runs);
    this.film = film[0]; this.owed = film[1];
    this.unsure();
    if this.trek.level <= 40 { this.tell("twin"); }
    true
}
// Runs with their last step taken back, which can be the start of a run, or () at the very beginning
fn less(runs) {
    let last = runs[runs.len() - 1];
    if last == "" { if runs.len() == 1 { return (); } runs.pop(); return runs; }
    runs[runs.len() - 1] = last.sub_string(0, last.len() - 1);
    runs
}
fn undo_one() {
    if this.won > 0 || this.back != () { return false; }
    let runs = this.less(this.runs);
    if runs == () { return false; }
    this.runs = runs; this.settle(); sound("back");
    true
}
// The run again from its start, or at its start, all of them
fn again() {
    if this.won > 0 || this.back != () || (this.runs.len() == 1 && this.steps() == 0) { return false; }
    if this.steps() == 0 { this.runs = [""]; } else { this.runs[this.runs.len() - 1] = ""; }
    this.settle(); sound("rewind");
    true
}

/* ---- Whether there's a way, and which ---- */
// `known` is a way out as whole runs. While the steps so far are the beginning of it, nothing has to be looked for. Else
// a way is looked for a little at a time, first without another twin, and then with one more.

fn on_known(runs) {
    let n = runs.len();
    if n > this.known.len() { return false; }
    for i in 0..n - 1 { if runs[i] != this.known[i] { return false; } }
    this.known[n - 1].starts_with(runs[n - 1])
}
// "way", "never", "looking", or "far" when there's too much still to come to say
fn look(runs, many) {
    if this.on_known(runs) { return "way"; }
    let film = this.film_of(runs); let at = film[0][film[0].len() - 1]; let steps = film[0].len() - 1;
    let hall = this.hall; let sand = this.plan.sand; let n = runs.len(); let left = this.runs_left(runs);
    let recs = []; for run in runs { recs.push(steps_of(run)); }
    hall.dream = false;
    let base = "" + this.setup; for i in 0..n - 1 { base += "|" + runs[i]; }
    if film[1].len() == 0 {
        recs[n - 1] = (); hall.recs = recs;
        at[0] = min(at[0], hall.cap); at[at.len() - 1] = 0;
        let name = "one" + base;
        let found = hall.search(name, "steps_from", at, many);
        if !found.done { return "looking"; }
        if found.left >= 0 && (sand == 0 || steps + found.left <= sand) {
            let known = runs.extract(0, n - 1); let last = runs[n - 1];
            while found.steps.len() > 0 { let to = found.steps[0]; last += to[0]; found = hall.search(name, "steps_from", to[1], 50); }
            known.push(last); this.known = known;
            return "way";
        }
    }
    if left == 0 { return "never"; }
    if left > 1 { return "far"; }
    recs = []; for run in runs { recs.push(steps_of(run)); }
    recs.push(()); hall.recs = recs; hall.loose = n - 1;
    let name = "two" + base + "|" + runs[n - 1];
    let from = hall.first();
    let found = hall.search(name, "steps_from", from, many);
    if !found.done { return "looking"; }
    if found.left < 0 || (sand > 0 && found.left > sand) { return "never"; }
    let more = ""; let next = ""; let long = recs[n - 1].len();
    while found.steps.len() > 0 {
        let to = found.steps[0];
        // (The one who's loose only adds to its run once all of it was done again)
        if from[2 + (n - 1) * 2 + 1] >= long { more += to[0].sub_string(0, 1); }
        next += to[0].sub_string(1, 1);
        from = to[1];
        found = hall.search(name, "steps_from", from, 50);
    }
    while more.ends_with(".") { more = more.sub_string(0, more.len() - 1); }
    let known = runs; known[n - 1] += more;
    // (Floor that somebody else would hold up then may be gone now)
    if !this.can_do(known) { return "far"; }
    known.push(next);
    this.known = known;
    "way"
}

// Whether the last of some runs can be done as it's written
fn can_do(runs) {
    let film = this.film_of(runs)[0]; let steps = steps_of(runs[runs.len() - 1]);
    for i in 0..steps.len() { let at = film[i]; let to = film[i + 1]; if steps[i] < 4 && at[at.len() - 2] == to[to.len() - 2] { return false; } }
    true
}

fn think() {
    if this.won > 0 || this.back != () || this.queue.len() > 0 { return; }
    let many = if this.asked { 14 } else { 4 };
    if this.state == "new" {
        let got = this.look(this.runs, many);
        if got == "looking" { return; }
        this.state = got;
        if got == "never" { this.state = "seek"; this.seek = this.less(this.runs); sound("oh"); }
        // (With another run still to come, every step back would take a long look, so it goes to where the way is known)
        if got == "far" || (got == "never" && this.runs_left(this.runs) > 0) { this.seek = this.less(this.runs); while !this.on_known(this.seek) { this.seek = this.less(this.seek); } }
    }
    if this.state == "seek" {
        if this.seek == () { this.seek = [""]; this.state = "lost"; return; }
        let got = this.look(this.seek, many);
        if got == "looking" { return; }
        if got == "never" { this.seek = this.less(this.seek); } else { this.state = "lost"; }
    }
    if this.asked {
        if this.state == "way" { this.asked = false; this.hints += 1; this.tip = this.next_step(); sound("idea"); }
        if this.state == "far" { this.asked = false; this.tip = "back"; sound("idea"); }
        if this.state == "lost" { this.asked = false; }
    }
}
fn next_step() {
    let n = this.runs.len(); let way = this.known[n - 1]; let run = this.runs[n - 1];
    if run.len() < way.len() { way.sub_string(run.len(), 1) } else { "rewind" }
}
// The first press shows what to do, and the second does it
fn hint() {
    if this.won > 0 || this.back != () { return false; }
    this.queue = [];
    if this.state == "lost" { return this.go_back(); }
    if this.tip == "back" { return this.go_back(); }
    if this.tip == "rewind" { return this.rewind(); }
    if this.tip != "" { return this.go_way("urdl.".index_of(this.tip)); }
    this.asked = true;
    this.think();
    true
}
fn go_back() { if this.seek == () || (this.state != "lost" && this.state != "far") { return false; } this.runs = this.seek; this.settle(); sound("rewind"); true }
fn steps_in(runs) { let n = 0; for run in runs { n += run.len(); } n }

/* ---- Time ---- */

fn pace() { 0.19 }
fn on_frame(seconds) {
    this.time += seconds;
    if this.on_map() { return true; }
    if this.back != () {
        this.back_at -= seconds * max(this.back.len() / 0.8, 9.0);
        if this.back_at <= 0.0 { this.back = (); }
        return true;
    }
    if this.talk_frame(seconds) { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.bump != () { this.bump[1] -= seconds; if this.bump[1] <= 0.0 { this.bump = (); } }
    if this.trek.screen == "end" { return true; }
    if this.won > 0 { this.end -= seconds; if this.end <= 0.0 { this.finish(); } return true; }
    if this.wait > 0.0 { this.wait -= seconds; }
    else if this.queue.len() > 0 { let way = this.queue.remove(0); this.go_way(way); this.wait = pace(); }
    let way = this.held_way(seconds, pace());
    if way >= 0 { this.go_way(way); }
    // Waiting goes on while its button is held
    if pressing("wait") { this.held = (this.held ?? 0.0) + seconds; if this.held > 0.5 { this.held -= pace(); this.go_way(4); } }
    this.think();
    true
}
fn finish() {
    this.trek_won(this.won);
    this.trek.screen = "end";
    sound("win");
    if this.trek.level == trek_last() { this.tell("end"); }
}

/* ---- What the player does ---- */

fn begin(n) {
    this.load(n);
    if n > trek_last() { this.tell("wild"); } else { this.tell("room" + n); }
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    // (Nothing to press until the end is told, or leaving now would lose it)
    if this.won > 0 { return []; }
    let left = this.runs_left(this.runs); let none = this.steps() == 0;
    let row = riddle_row([["undo", 0.9, "Undo", "Take back a step", none && this.runs.len() == 1], ["again", 0.9, "Again", if none { "Start the room again" } else { "Start this run again" }, none && this.runs.len() == 1], ["rewind", 1.35, if left == 0 { "No more" } else { "Rewind" }, "Rewind time, and play beside your past self", left == 0 || none], ["wait", 0.9, "Wait", "Wait for a moment"], ["hint", 0.9, if this.asked { "Hm..." } else if this.tip != "" { "Do it" } else { "Hint" }, if this.tip != "" { "Do what's shown" } else { "Show a good step" }]]);
    for s in row { if s.id == "wait" { s.hold = true; } all.push(s); }
    if this.state == "lost" || this.tip == "back" { all.push(#{ id: "good", x: 0.14, y: view_height() - 0.285, w: 0.72, h: 0.1, label: "Go back to when it could be done" }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    let done = switch id {
        "map" => { this.back = (); return this.trek_spot(id); }
        "undo" => this.undo_one(),
        "again" => this.again(),
        "rewind" => this.rewind(),
        "wait" => { this.queue = []; this.go_way(4) }
        "hint" => this.hint(),
        "good" => this.go_back(),
        _ => false
    };
    if done { "keep" } else { false }
}

fn on_press(x, y) { if this.trek.screen != "play" || this.talking() || this.won > 0 || this.back != () { return false; } this.press = [x, y, x, y]; true }
fn on_move(x, y) { if this.press == () { return false; } this.press[2] = x; this.press[3] = y; true }
fn on_release(x, y) {
    if this.press == () { return false; }
    let dx = x - this.press[0]; let dy = y - this.press[1];
    this.press = (); this.queue = [];
    // A swipe is one step
    if max(abs(dx), abs(dy)) > 0.055 { return this.go_way(if abs(dx) > abs(dy) { if dx > 0 { 1 } else { 3 } } else if dy > 0 { 2 } else { 0 }); }
    let q = this.square_at(x, y);
    if q < 0 { return false; }
    if q == this.me() { return this.go_way(4); }
    let way = this.route_to(q, false);
    if way.len() == 0 && this.runs_left(this.runs) > 0 { way = this.route_to(q, true); }
    if way.len() == 0 { sound("no"); this.say(if this.hall.shut(this.now(), q) { "It's shut. A twin has to open it." } else { "There's no way there now." }); return true; }
    this.queue = way; this.wait = 0.0;
    true
}
// The steps to a square, through shut doors or not
fn route_to(q, through) {
    let hall = this.hall; let at = this.now(); let from = [];
    for i in 0..hall.kind.len() { from.push(-1); }
    let line = [this.me()]; from[line[0]] = 9; let i = 0;
    while i < line.len() {
        let p = line[i]; i += 1;
        if p == q { let way = []; while from[p] != 9 { way.insert(0, from[p]); p = hall.nb[p][(from[p] + 2) % 4]; } return way; }
        for w in 0..4 { let to = hall.nb[p][w]; if to >= 0 && from[to] < 0 && (!hall.shut(at, to) || (through && !hall.gone(at, to))) { from[to] = w; line.push(to); } }
    }
    []
}
fn square_at(x, y) {
    this.look_at_it();
    let best = -1; let least = 0.085;
    for i in 0..this.hall.at.len() { let c = this.hall.at[i]; let p = on_screen(c[1], 0.1, c[0]); if p != () { let d = distance(p.x, p.y, x, y); if d < least { least = d; best = i; } } }
    best
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    let way = key_way(key);
    if way >= 0 { this.queue = []; this.held = 0.0; return this.go_way(way); }
    switch key {
        "z" | "Backspace" => this.on_spot("undo"),
        "r" => this.on_spot("again"),
        "t" => this.on_spot("rewind"),
        "h" => this.on_spot("hint"),
        "b" => if this.state == "lost" { this.on_spot("good") } else { false },
        "m" => this.on_spot("map"),
        _ => if act { this.on_spot("wait") } else { false }
    }
}

fn status() {
    if this.on_map() { return ""; }
    this.trek_name() + ", " + this.plan.name + ". Run " + this.runs.len() + " of " + this.plan.selves + ", step " + this.steps() + if this.state == "lost" { ". There's no way out from here" } else { "" }
}
fn finished() { false }
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Time Twin: " + counted(n, "room") + " with a little help from myself, " + counted(this.trek_total(), "star") } }

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
fn next_press() {
    let next = this.trek_demo();
    if next != () { return next; }
    if this.won > 0 || this.back != () || this.queue.len() > 0 { return (); }
    let step = this.next_step();
    // Before a run begins, and before it's rewound, there's something to think about
    if (step == "rewind" || this.steps() == 0) && this.tip != step { this.tip = step; return ["wait", 1.6]; }
    if step == "rewind" { return #{ act: ["spot", "rewind"], aim: 0.9, rest: 0.8 }; }
    if step == "." { return #{ act: ["spot", "wait"], aim: 0.35, rest: 0.2 }; }
    this.look_at_it();
    let to = this.hall.at[this.hall.nb[this.me()]["urdl".index_of(step)]]; let p = on_screen(to[1], 0.1, to[0]);
    #{ act: ["press", p.x, p.y], aim: 0.35, rest: 0.2 }
}

/* ---- Drawing ---- */

fn wide() { this.plan.rows[0].len() }
fn deep() { this.plan.rows.len() }
fn look_at_it() {
    let w = this.wide(); let d = this.deep();
    let across = max(w + 0.5, d * 0.83 + 0.9);
    let far = across * 1.7;
    let x = (w - 1) / 2.0; let z = (d - 1) / 2.0 + 0.12;
    camera(x, far * 0.84, z + far * 0.56, x, 0, z, 34);
}

fn draw() {
    let page = if this.on_map() { this.trek.page } else { this.land };
    let land = content("lands")[page];
    if this.on_map() { this.draw_map(land, page); this.draw_talk(); return; }
    this.look_at_it();
    sky(land.sky[0], land.sky[1]);
    haze(land.sky[1], 26, 70);
    sunlight(land.sun[0], land.sun[1], land.sun[2], land.sun[3]);
    // How things stand, or stood, while time runs back
    let film = this.back ?? this.film;
    let at = if this.back != () { film[limit(this.back_at.round().to_int(), 0, film.len() - 1)] } else { this.now() };
    this.draw_place(land, page);
    this.draw_parts(at, land);
    this.draw_everyone(at);
    this.draw_words(at);
    this.draw_talk();
}

// The clock the room stands on, with a hand that goes on with every step, and the room's walls and floor
fn draw_place(land, page) {
    let w = this.wide(); let d = this.deep();
    let x = (w - 1) / 2.0; let z = (d - 1) / 2.0; let wide = distance(0, 0, w, d) + 1.9;
    this.draw_around(land, page, x, z, wide);
    if model("clock", this.setup) { draw_clock(land, wide); end_model(); }
    solid_model("clock", #{ x: x, y: -0.34, z: z });
    let turn = if this.back != () { this.back_at } else { glide("hand", this.steps() * 1.0) } * 30.0;
    let hand = wide / 2.0 - 0.55; let a = turn / 57.29578;
    solid_block(#{ x: x + sin(a) * hand, y: -0.13, z: z - cos(a) * hand, w: 0.42, h: 0.14, d: 0.9, round: 0.06, turn: -turn, color: "star", look: "glow" });
    if model("room", this.setup) { this.draw_room(land, page); end_model(); }
    solid_model("room", #{ x: 0, y: 0, z: 0 });
}
fn draw_clock(land, wide) {
    solid_can(#{ x: 0, y: -0.12, z: 0, w: wide + 0.6, h: 0.5, round: 0.18, color: land.rim });
    solid_can(#{ x: 0, y: 0.08, z: 0, w: wide, h: 0.2, round: 0.06, color: land.face });
    // Rings of light, and a longer mark for every quarter of an hour
    for part in [0.985, 0.8] { solid_can(#{ x: 0, y: 0.17 + (1.0 - part) * 0.05, z: 0, w: wide * part, h: 0.03, color: land.rim }); solid_can(#{ x: 0, y: 0.175 + (1.0 - part) * 0.05, z: 0, w: wide * part - 0.14, h: 0.03, color: land.face }); }
    for i in 0..60 {
        let a = i * 0.10472; let r = wide / 2.0 - 0.5;
        if i % 5 != 0 { solid_ball(#{ x: sin(a) * (r + 0.16), y: 0.19, z: -cos(a) * (r + 0.16), size: 0.1, color: land.mark }); continue; }
        let quarter = i % 15 == 0;
        solid_block(#{ x: sin(a) * r, y: 0.2, z: -cos(a) * r, w: if quarter { 0.3 } else { 0.17 }, h: 0.07, d: if quarter { 0.72 } else { 0.5 }, round: 0.03, turn: -i * 6, color: land.mark, look: "glow" });
    }
}
fn draw_room(land, page) {
    let rows = this.plan.rows; let w = this.wide(); let d = this.deep();
    solid_block(#{ x: (w - 1) / 2.0, y: -0.16, z: (d - 1) / 2.0, w: w - 0.5, h: 0.2, d: d - 0.5, round: 0.08, color: land.under });
    for r in 0..d { for c in 0..w {
        let letter = rows[r].sub_string(c, 1); let k = r * 17 + c * 5 + this.setup;
        if letter == "#" {
            let edge = r == 0 || c == 0 || r == d - 1 || c == w - 1;
            let h = if edge { 0.34 } else { 0.52 } + luck(k) * 0.05;
            solid_block(#{ x: c, y: h / 2.0 - 0.08, z: r, w: 1.0, h: h, d: 1.0, round: 0.09, color: land.wall[(r + c) % 2], look: land.wall_look });
            if !edge || luck(k + 2) > 0.8 { topping(page, c, h - 0.08, r, k); }
        } else if letter != "," {
            solid_block(#{ x: c, y: -0.06, z: r, w: 0.97, h: 0.12, d: 0.97, round: 0.035, color: land.floor[(r + c) % 2], look: land.floor_look });
        }
    } }
}
// What's on a wall
fn topping(page, x, y, z, k) {
    if luck(k + 9) < 0.45 { return; }
    switch page {
        0 => for i in 0..3 { solid_ball(#{ x: x + luck(k + i) * 0.6 - 0.3, y: y + 0.03, z: z + luck(k + i + 5) * 0.6 - 0.3, size: 0.15, color: ["#ffffff", "#ffd23f", "#ff8fc8"][(k + i) % 3] }); },
        1 => { put_can(x, y + 0.03, z, 0.34, 0.05, "#7a3f8f"); put_can(x, y + 0.32, z, 0.34, 0.05, "#7a3f8f"); solid_can(#{ x: x, y: y + 0.11, z: z, w: 0.26, h: 0.13, top: 0.25, color: "#ffd98a", look: "jelly" }); solid_can(#{ x: x, y: y + 0.24, z: z, w: 0.07, h: 0.13, top: 3.8, color: "#fff1c8", look: "jelly" }); },
        2 => grow_glowcap(x, y - 0.03, z, 0.34, 0.24 + luck(k) * 0.15, 0.04, "#cfd8ff", ["#7ae0ff", "#c08aff", "#ffd36a"][k % 3], "glow"),
        _ => gear(x, y + 0.05, z, 0.62, k % 2)
    }
}
fn gear(x, y, z, size, kind) {
    let color = if kind == 0 { "#ffc53d" } else { "#ff8f6b" };
    solid_can(#{ x: x, y: y, z: z, w: size * 0.78, h: 0.1, round: 0.02, color: color });
    for i in 0..8 { let a = i * 0.785398; solid_block(#{ x: x + sin(a) * size * 0.42, y: y, z: z + cos(a) * size * 0.42, w: size * 0.17, h: 0.1, d: size * 0.2, round: 0.02, turn: i * 45, color: color }); }
    solid_can(#{ x: x, y: y + 0.05, z: z, w: size * 0.3, h: 0.09, round: 0.02, color: "#5a3f8f" });
}

// Doors, buttons, and all that can change
fn door_color(k) { ["", "moon", "bolt", "gem", "gold", "lever", "lever", "bell", "bell"][k] }
fn draw_parts(at, land) {
    let hall = this.hall; let level = "" + this.setup + " "; let rows = this.plan.rows;
    let spin = this.time * 40.0;
    for i in 0..hall.at.len() {
        let r = hall.at[i][0]; let c = hall.at[i][1]; let k = hall.kind[i]; let what = hall.has[i];
        if k == 9 {
            let here = !hall.gone(at, i);
            let drop = glide(level + "crust" + i, if here { 0.0 } else { 1.0 });
            solid_block(#{ x: c, y: -0.07, z: r, w: 0.96, h: 0.06, d: 0.96, color: "#2a1f4a" });
            if drop < 0.98 {
                for j in 0..4 { let dx = (j % 2) * 0.46 - 0.23; let dz = (j / 2) * 0.46 - 0.23; solid_block(#{ x: c + dx * (1.0 + drop * 0.3), y: -0.01 - drop * (0.5 + j * 0.12), z: r + dz, w: 0.43 * (1.0 - drop * 0.4), h: 0.08, d: 0.43 * (1.0 - drop * 0.4), round: 0.02, turn: drop * (30 + j * 20), roll: drop * 40, color: if j % 3 == 0 { "crust" } else { "crust2" } }); }
            }
        }
        else if k > 0 {
            let up = glide(level + "door" + i, if hall.shut(at, i) { 1.0 } else { 0.0 });
            let color = door_color(k);
            // It stands across the way that people go, between two posts, and sinks into the floor when it opens
            let across = hall.nb[i][0] < 0 && hall.nb[i][2] < 0; let turn = if across { 90 } else { 0 };
            if model("posts " + color) { build_posts(color); end_model(); }
            if model("gate " + color) { build_gate(color); end_model(); }
            solid_model("posts " + color, #{ x: c, y: (up - 1.0) * 0.52, z: r, turn: turn });
            solid_block(#{ x: c, y: 0.0, z: r, w: if across { 0.34 } else { 0.98 }, h: 0.05, d: if across { 0.98 } else { 0.34 }, round: 0.02, color: mix(color, "ink", 0.3) });
            if up > 0.02 { solid_model("gate " + color, #{ x: c, y: (up - 1.0) * 0.76, z: r, turn: turn }); }
        }
        switch what {
            1 | 2 | 3 => {
                let color = door_color(what); let down = hall.stands(at, i);
                let up = glide(level + "button" + i, if down { 0.02 } else { 0.11 });
                if model("button " + color) {
                    solid_can(#{ y: 0.02, w: 0.9, h: 0.06, round: 0.02, color: mix(color, "ink", 0.5) }); solid_can(#{ y: 0.05, w: 0.8, h: 0.05, round: 0.02, color: "#cfd6ee" });
                    solid_can(#{ y: 0.075, w: 0.72, h: 0.02, color: mix(color, "ink", 0.65) }); for n in 0..8 { let a = n * 0.7854 + 0.39; put_can(sin(a) * 0.42, 0.055, cos(a) * 0.42, 0.055, 0.03, "#cfd6ee"); }
                    end_model();
                }
                solid_model("button " + color, #{ x: c, y: 0, z: r });
                solid_can(#{ x: c, y: 0.03 + up, z: r, w: 0.66, h: 0.12, round: 0.05, color: if down { mix(color, "light", 0.4) } else { color }, look: if down { "glow" } else { "plain" } });
                solid_can(#{ x: c, y: 0.092 + up, z: r, w: 0.5, h: 0.015, round: 0.006, color: mix(color, "light", 0.22) });
            }
            4 => if (at[1] & 1) == 0 { solid_model_key(c, 0.42 + wave(1.1, 0) * 0.06, r, spin); },
            5 => {
                let on = glide(level + "lever" + i, if (at[1] & 2) != 0 { 1.0 } else { -1.0 });
                if model("lever stand") {
                    // A plate with bolts, and two cheeks with a slot between them that the arm moves in
                    put_box(0, 0.04, 0, 0.8, 0.08, 0.5, "#4a3a78", 0.03); for a in [-1, 1] { for b in [-1, 1] { put_can(a * 0.33, 0.09, b * 0.18, 0.08, 0.03, "gold"); } }
                    for s in [-1, 1] { solid_can(#{ y: 0.1, z: s * 0.11, w: 0.46, h: 0.09, tilt: 90, round: 0.02, color: "#6a55a8" }); solid_can(#{ y: 0.12, z: s * 0.16, w: 0.14, h: 0.04, tilt: 90, color: "gold" }); }
                    end_model();
                }
                if model("lever arm") { put_can(0, 0.24, 0, 0.09, 0.4, "#e8ecff"); solid_can(#{ y: 0.4, w: 0.14, h: 0.06, round: 0.02, color: "gold" }); solid_ball(#{ y: 0.5, w: 0.21, h: 0.24, color: "lever", look: "glow" }); end_model(); }
                solid_model("lever stand", #{ x: c, y: 0, z: r }); solid_model("lever arm", #{ x: c, y: 0.08, z: r, roll: on * 34 });
            }
            6 => this.draw_exit(c, r),
            _ => ()
        }
    }
    // The twins' ways: where each still goes, and where it stops
    if this.back == () && this.won == 0 { this.draw_ways(at); }
}
// Two posts with a groove for the gate. They sink halfway with it, so they don't hide who walks through
fn build_posts(color) {
    let dark = mix(color, "ink", 0.45);
    for s in [-1, 1] {
        put_box(s * 0.43, 0.06, 0, 0.17, 0.12, 0.36, dark, 0.03); solid_can(#{ x: s * 0.43, y: 0.44, z: 0, w: 0.15, h: 0.8, round: 0.02, color: mix(color, "ink", 0.12) });
        for y in [0.2, 0.72] { solid_can(#{ x: s * 0.43, y: y, z: 0, w: 0.19, h: 0.06, round: 0.02, color: "gold" }); } solid_can(#{ x: s * 0.43, y: 0.86, z: 0, w: 0.2, h: 0.06, round: 0.02, color: "gold" }); put_ball(s * 0.43, 0.95, 0, 0.15, mix(color, "light", 0.3));
    }
}
// Its gate: bars between two rails, with a plate for its sign. The one for a key is a whole door with a lock
fn build_gate(color) {
    let pale = mix(color, "light", 0.4);
    if color == "gold" {
        for i in 0..4 { put_box((i - 1.5) * 0.18, 0.38, 0, 0.17, 0.72, 0.1, if i % 2 == 0 { "#7a4fd0" } else { "#8a5fe0" }, 0.02); }
        for y in [0.12, 0.64] { put_box(0, y, 0, 0.74, 0.08, 0.14, "gold", 0.025); for i in 0..4 { put_ball((i - 1.5) * 0.18, y, 0.07, 0.05, "#fff0b0"); } }
        solid_can(#{ y: 0.58, z: 0.04, w: 0.44, h: 0.14, tilt: 90, round: 0.03, color: "gold" });
        return;
    }
    for y in [0.06, 0.7] { put_box(0, y, 0, 0.74, 0.09, 0.13, if y > 0.5 { pale } else { color }, 0.03); }
    for i in 0..5 { solid_can(#{ x: (i - 2) * 0.15, y: 0.4, z: 0, w: 0.075, h: 0.68, color: color, look: "jelly" }); solid_can(#{ x: (i - 2) * 0.15, y: 0.8, z: 0, w: 0.09, h: 0.13, top: 0.05, color: pale }); }
    solid_can(#{ y: 0.56, z: 0.02, w: 0.48, h: 0.12, tilt: 90, round: 0.03, color: pale }); solid_can(#{ y: 0.56, z: 0.05, w: 0.39, h: 0.08, tilt: 90, round: 0.02, color: mix(color, "ink", 0.25) });
}
fn solid_model_key(x, y, z, turn) {
    if model("key") { put_key(0, 0, 0, 1.0, "gold"); end_model(); }
    solid_model("key", #{ x: x, y: y, z: z, turn: turn });
}
// The way out: a small clock that shines, with hands that turn
fn draw_exit(x, z) {
    solid_can(#{ x: x, y: 0.04, z: z, w: 0.94, h: 0.12, round: 0.05, color: "star" });
    solid_can(#{ x: x, y: 0.085, z: z, w: 0.72, h: 0.05, round: 0.02, color: "#3a2f8a" });
    for i in 0..4 { let a = i * 1.5708; solid_ball(#{ x: x + sin(a) * 0.29, y: 0.115, z: z + cos(a) * 0.29, size: 0.07, color: "star", look: "glow" }); }
    for hand in [[0.3, 90.0], [0.2, 22.0]] { let a = this.time * hand[1] / 57.3; solid_block(#{ x: x + sin(a) * hand[0] / 2.0, y: 0.11, z: z - cos(a) * hand[0] / 2.0, w: 0.06, h: 0.03, d: hand[0], round: 0.015, turn: -this.time * hand[1], color: "light", look: "glow" }); }
    for i in 0..3 { let part = (this.time * 0.35 + i / 3.0) % 1.0; solid_can(#{ x: x, y: 0.1 + part * 0.9, z: z, w: 0.86 - part * 0.2, h: 0.03, color: fade("star", 0.3 * (1.0 - part)), look: "glow" }); }
}
fn draw_ways(at) {
    let hall = this.hall;
    for i in 0..this.runs.len() - 1 {
        let q = at[2 + i * 2]; let rec = steps_of(this.runs[i]); let shift = (i - 0.5) * 0.16;
        for j in at[3 + i * 2]..rec.len() {
            if rec[j] == 4 { continue; }
            let from = hall.at[q]; q = hall.nb[q][rec[j]]; let to = hall.at[q];
            for n in 1..3 { let t = n / 2.0; solid_ball(#{ x: from[1] + (to[1] - from[1]) * t + shift, y: 0.06, z: from[0] + (to[0] - from[0]) * t + shift, size: 0.11, color: "twin" + i, look: "glow" }); }
        }
        let end = hall.at[q];
        if q != at[2 + i * 2] { for n in 0..8 { let a = n * 0.7854 + this.time; solid_ball(#{ x: end[1] + sin(a) * 0.4, y: 0.1, z: end[0] + cos(a) * 0.4, size: 0.1, color: "twin" + i, look: "glow" }); } }
    }
}

fn draw_everyone(at) {
    let hall = this.hall; let n = (at.len() - 2) / 2; let level = "" + this.setup + " ";
    for i in 0..n {
        let me = i == n - 1; let cell = hall.at[at[2 + i * 2]];
        // (Those who share a square stand a little apart)
        let same = 0; let before = 0;
        for j in 0..n { if at[2 + j * 2] == at[2 + i * 2] { same += 1; if j < i { before += 1; } } }
        let side = if same > 1 { (before - (same - 1) / 2.0) * 0.3 } else { 0.0 };
        let name = level + if me { "me" } else { "twin" + i };
        let x = glide(name + "x", cell[1] + side); let z = glide(name + "z", cell[0] + if same > 1 { before * 0.12 } else { 0.0 });
        if me && this.bump != () { let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][this.bump[0]]; let much = sin(this.bump[1] / 0.16 * 3.14159) * 0.16; x += d[0] * much; z += d[1] * much; }
        let y = if hall.has[at[2 + i * 2]] > 0 { 0.1 } else { 0.01 };
        if me { solid_can(#{ x: x, y: y + 0.01, z: z, w: 0.86, h: 0.03, color: fade("light", 0.75), look: "glow" }); }
        let waits = !me && this.back == () && this.steps() > 0 && at[3 + i * 2] < this.runs[i].len() && this.film.len() > 1 && this.film[this.film.len() - 2][3 + i * 2] == at[3 + i * 2];
        solid_goo(#{ name: name, x: x, y: y, z: z, size: if me { 0.76 } else { 0.7 }, color: if me { "hero" } else { "twin" + i }, clear: if me { 0.7 } else { 0.95 }, marks: if me { "none" } else { ["stripes", "spots", "swirl"][i] }, mark: "light", glow: if me { 0.0 } else { 0.35 }, mood: if this.back != () { "dizzy" } else if this.won > 0 { "joy" } else if waits { "surprised" } else if this.state == "lost" { "worried" } else { "happy" }, turn: 0 });
    }
}

// Small signs over what's in the room
fn mark_at(name, c, y, r, size, color) { let p = on_screen(c, y, r); if p != () { plain_sign(name, p.x - size / 2.0, p.y - size / 2.0, size, size, color); } }
fn draw_words(at) {
    let h = view_height(); let hall = this.hall;
    if this.trek.screen == "end" {
        if !this.talking() { this.draw_trek_end(#{ title: ["Out at last!", "Well timed!", "Right on time!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: riddle_tells(this.steps(), "step", this.hints, this.plan.par) }); }
        return;
    }
    let unit = 0.62 / max(this.wide() * 1.0, this.deep() * 0.83);
    for i in 0..hall.at.len() {
        let r = hall.at[i][0]; let c = hall.at[i][1]; let k = hall.kind[i]; let what = hall.has[i];
        if what > 0 && what < 4 && !hall.stands(at, i) { mark_at(["moon", "bolt", "gem"][what - 1], c, 0.16, r, unit * 0.52, "light"); }
        if k > 0 && k < 9 && hall.shut(at, i) {
            if k < 4 { mark_at(["moon", "bolt", "gem"][k - 1], c, 0.62, r, unit * 0.6, "light"); }
            else if k == 4 { let p = on_screen(c, 0.62, r); let s = unit * 0.3; plain_oval(p.x - s / 2.0, p.y - s * 0.7, s, s, "ink"); plain_triangle(p.x - s / 2.0, p.y - s * 0.2, s, s, "ink"); }
            else if k < 7 { let p = on_screen(c, 0.62, r); let s = unit * 0.34; line(p.x - s * 0.4, p.y + s * 0.6, p.x + s * 0.3, p.y - s * 0.4, s * 0.3, "light"); plain_oval(p.x + s * 0.05, p.y - s * 0.85, s * 0.6, s * 0.6, "light"); }
            else { mark_at("sun", c, 0.62, r, unit * 0.55, "light"); }
        }
        // How long until the bell, for the doors that mind it
        if (k == 7 || k == 8) && at[0] < this.plan.bell { let p = on_screen(c, 0.9, r); let s = 0.036; rect(p.x - s, p.y - s * 0.9 - 0.02, s * 2.0, s * 1.6, s * 0.7, paint("shade")); text("" + (this.plan.bell - at[0]), p.x, p.y - 0.02, 0.05, if k == 7 { "star" } else { "#ff9a8a" }); }
    }
    // The promises of this run
    if this.back == () { for o in this.owed { let p = on_screen(hall.at[o[0]][1], 1.0, hall.at[o[0]][0]); let s = 0.036; rect(p.x - s, p.y - s, s * 2.0, s * 2.0, s, "star"); text("?", p.x, p.y + 0.002, 0.056, "ink"); } }
    if this.talking() { return; }

    let used = this.steps() + this.hints; let sand = this.plan.sand;
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_title(this.plan.name), if sand > 0 { "Sand " + max(sand - this.steps(), 0) } else { "Steps " + used }, riddle_stars(used, this.plan.par));
    if this.back != () { let s = 0.3 + sin(this.time * 9.0) * 0.02; for i in 0..2 { plain_sign("arrow", 0.5 - s * 0.62 + i * s * 0.5, h / 2.0 - s / 2.0 - 0.05, s * 0.72, s * 0.72, fade("light", 0.75), 180); } return; }
    // What each twin does next
    for i in 0..this.runs.len() - 1 {
        let rec = steps_of(this.runs[i]); let from = at[3 + i * 2]; let y = 0.13 + i * 0.068;
        rect(0.17, y, 0.8, 0.06, 0.03, paint("shade"));
        goo(#{ name: "next" + i, x: 0.178, y: y + 0.004, size: 0.052, color: "twin" + i, mood: "happy", loose: 0 });
        if from >= rec.len() { text_left("stays here", 0.245, y + 0.032, 0.036, fade("light", 0.75)); }
        for j in 0..min(rec.len() - from, 13) { let x = 0.245 + j * 0.054; if rec[from + j] == 4 { plain_oval(x + 0.014, y + 0.022, 0.017, 0.017, "light"); } else { plain_sign("arrow", x, y + 0.008, 0.044, 0.044, if j == 0 { "star" } else { fade("light", 0.85) }, [-90, 0, 90, 180][rec[from + j]]); } }
    }
    let glows = if this.tip == "rewind" { "rewind" } else if this.tip == "." { "wait" } else if this.state != "lost" && this.runs_left(this.runs) > 0 && ((this.owed.len() > 0 && this.me() == hall.exit) || this.ended()) { "rewind" } else { "" };
    let spots = this.spots(); let row = [];
    for s in spots { if s.says != () { row.push(s); } }
    if this.won == 0 {
        draw_riddle_row(row, #{ rewind: if this.runs_left(this.runs) > 0 && this.steps() > 0 { paint("button") } else { paint("shade") }, hint: "#2f9e55" }, glows);
        for s in spots { if s.id == "good" { let n = steps_in(this.runs) - steps_in(this.seek); draw_button(s, if n == 1 { "Take back the last step" } else if n == 0 { "Back to the run before" } else { "Go back " + counted(n, "step") }, paint("good"), true); } }
    }
    let me = hall.at[this.me()];
    if this.tip.len() == 1 && this.tip != "." { draw_way(me[1], 0.35, me[0], "urdl".index_of(this.tip), "star"); }
    if this.state == "lost" { hint("There's no way out from here", h - 0.335); }
    else if this.tip == "back" { hint("Try another way from here", h - 0.335); }
    else if this.says_time > 0.0 { hint(this.says, h - 0.225); }
    else if this.plan.says != () && this.trek.level <= trek_last() { lines_in_pill(if type_of(this.plan.says) == "array" { this.plan.says[min(this.runs.len() - 1, this.plan.says.len() - 1)] } else { this.plan.says }, h - 0.24); }
}

/* ---- Where it all is ---- */

fn draw_around(land, page, x, z, wide) {
    let name = "around" + page;
    if model(name) {
        // Under the clock, far below, and what stands about
        switch page {
            0 => {
                solid_block(#{ x: 0, y: -1.7, z: 0, w: 90, h: 1, d: 90, color: "#7ccf5a", look: "grass" });
                for i in 0..34 { let a = i * 2.39996; let r = 8.0 + luck(i * 3) * 8.0; solid_tree(#{ x: sin(a) * r, y: -1.2, z: cos(a) * r, w: 1.7 + luck(i) * 0.8, h: 2.0 + luck(i + 7) * 1.4, color: ["#6fc24a", "#8ed35a", "#ff9fc0"][i % 3], trunk: "#7a5a78", seed: i }); }
                for i in 0..60 { let a = i * 2.39996; let r = 6.6 + luck(i * 5 + 1) * 5.0; put_ball(sin(a) * r, -1.1, cos(a) * r, 0.2, ["#ffffff", "#ffd23f", "#ff8fc8", "#a48bff"][i % 4]); }
            }
            1 => {
                solid_block(#{ x: 0, y: -1.7, z: 0, w: 90, h: 1, d: 90, color: "#ffa07a", look: "sand" });
                for i in 0..12 { let a = i * 2.39996; let r = 9.0 + luck(i * 3) * 7.0; solid_ball(#{ x: sin(a) * r, y: -1.5, z: cos(a) * r, w: 5.0 + luck(i) * 4.0, h: 1.6 + luck(i + 2) * 1.6, d: 3.0 + luck(i + 4) * 2.0, color: if i % 2 == 0 { "#ff9270" } else { "#ffb48a" }, look: "sand" }); }
                for i in 0..8 { let a = i * 0.785 + 0.4; let r = 6.6 + luck(i) * 0.9; hourglass(sin(a) * r, -1.2, cos(a) * r, 0.8 + luck(i + 3) * 0.6); }
                for i in 0..7 { let a = i * 0.9 + 0.1; let r = 8.6 + luck(i + 8); grow_palm(sin(a) * r, -1.2, cos(a) * r, 0.9, 2.4 + luck(i), luck(i + 5) - 0.5); }
            }
            2 => {
                solid_block(#{ x: 0, y: -1.7, z: 0, w: 90, h: 1, d: 90, color: "#2c4a7a", look: "grass" });
                for i in 0..30 { let a = i * 2.39996; let r = 8.0 + luck(i * 3) * 8.0; solid_tree(#{ x: sin(a) * r, y: -1.2, z: cos(a) * r, w: 1.6 + luck(i) * 0.6, h: 2.6 + luck(i + 7) * 1.6, color: if i % 2 == 0 { "#3f7a9a" } else { "#4a5fae" }, trunk: "#4a3a68", seed: i, kind: "pine" }); }
                for i in 0..22 { let a = i * 2.39996 + 1.0; let r = 6.6 + luck(i * 5) * 3.0; grow_glowcap(sin(a) * r, -1.2, cos(a) * r, 0.5 + luck(i) * 0.5, 0.5 + luck(i + 3) * 0.8, 0.1, "#cfd8ff", ["#7ae0ff", "#c08aff", "#ffd36a", "#ff9ad0"][i % 4], "glow"); }
            }
            _ => {
                solid_block(#{ x: 0, y: -4.0, z: 0, w: 90, h: 1, d: 90, color: "#5b2f7a" });
                for i in 0..6 { let a = i * 1.047 + 0.5; solid_can(#{ x: sin(a) * 9.5, y: 0, z: cos(a) * 9.5, w: 0.9, h: 9, color: "#8a4fae" }); solid_can(#{ x: sin(a) * 9.5, y: -0.6, z: cos(a) * 9.5, w: 1.3, h: 0.3, round: 0.1, color: "#ffc53d" }); }
            }
        }
        end_model();
    }
    solid_model(name, #{ x: x, y: 0, z: z });
    if page == 3 {
        if model("big gear") { solid_can(#{ x: 0, y: 0, z: 0, w: 3.6, h: 0.3, round: 0.05, color: "#ffb93a" }); for i in 0..14 { let a = i * 0.448799; solid_block(#{ x: sin(a) * 1.9, y: 0, z: cos(a) * 1.9, w: 0.42, h: 0.3, d: 0.5, round: 0.05, turn: i * 25.714, color: "#ffb93a" }); } solid_can(#{ x: 0, y: 0.1, z: 0, w: 2.4, h: 0.3, round: 0.05, color: "#e08a3a" }); solid_can(#{ x: 0, y: 0.25, z: 0, w: 0.8, h: 0.3, round: 0.08, color: "#fff1b8" }); end_model(); }
        for i in 0..9 { let a = i * 0.698 + 0.2; let r = 6.9 + (i % 2) * 1.7; solid_model("big gear", #{ x: x + sin(a) * r, y: -1.6 - (i % 3) * 0.6, z: z + cos(a) * r, size: 0.75 + luck(i) * 0.7, turn: this.time * (if i % 2 == 0 { 14 } else { -11 }) }); }
    }
}
fn hourglass(x, y, z, size) {
    let s = size;
    for up in [0.05, 1.95] { solid_can(#{ x: x, y: y + up * s, z: z, w: 1.1 * s, h: 0.14 * s, round: 0.04, color: "#7a3f8f" }); }
    solid_can(#{ x: x, y: y + 0.52 * s, z: z, w: 0.86 * s, h: 0.86 * s, top: 0.16, color: "#ffd98a" });
    solid_can(#{ x: x, y: y + 1.42 * s, z: z, w: 0.14 * s, h: 0.9 * s, top: 6.0, color: "#fff4d8", look: "jelly" });
    for i in 0..3 { let a = i * 2.0944 + 0.5; put_can(x + sin(a) * 0.48 * s, y + s, z + cos(a) * 0.48 * s, 0.09 * s, 1.9 * s, "#7a3f8f"); }
}

fn draw_map(land, page) {
    camera(0, 15.5, 13.5, 0, 0, 0.4, 40);
    sky(land.sky[0], land.sky[1]); haze(land.sky[1], 26, 70);
    sunlight(land.sun[0], land.sun[1], land.sun[2], max(land.sun[3], 0.6));
    this.draw_around(land, page, 0, 0, 11);
    let name = "map clock" + page;
    if model(name) { draw_clock(land, 11.4); end_model(); }
    solid_model(name, #{ x: 0, y: -0.34, z: 0 });
    for hand in [[4.2, 6.0, 0.34], [2.8, 0.5, 0.5]] { let a = this.time * hand[1] / 57.3; solid_block(#{ x: sin(a) * hand[0] / 2.0, y: -0.08, z: -cos(a) * hand[0] / 2.0, w: hand[2], h: 0.12, d: hand[0], round: 0.05, turn: -this.time * hand[1], color: land.mark }); }
    solid_can(#{ x: 0, y: 0, z: 0, w: 0.9, h: 0.3, round: 0.1, color: "star" });
    this.draw_trek();
}

/* ---- The rules ---- */
// `this` is the hall: `nb` has each square's neighbors (up, right, down, left, or -1), `kind` what can shut it (1 to 3 doors,
// 4 a lock, 5 and 6 the lever's doors, 7 and 8 the bell's, 9 thin floor), `has` what lies there (1 to 3 buttons, 4 a key, 5 a
// lever, 6 the way out), `at` its [row, column], `recs` each one's run as numbers, with () for one that's free, `loose` who
// is free after its run, and `dream` whether the last one walks through what's shut.

fn hall_of(plan) {
    let hall = #{ nb: [], kind: [], has: [], at: [], bit: [], plates: [[], [], []], begin: 0, exit: 0, bell: plan.bell, cap: plan.bell, recs: [()], loose: -1, dream: false };
    let where = []; let crusts = 0;
    for r in 0..plan.rows.len() {
        let line = [];
        for c in 0..plan.rows[r].len() {
            let letter = plan.rows[r].sub_string(c, 1);
            if letter == "#" { line.push(-1); continue; }
            let i = hall.at.len(); line.push(i);
            hall.at.push([r, c]);
            hall.kind.push("ABCKTUNM,".index_of(letter) + 1);
            let has = "abcktX".index_of(letter) + 1;
            hall.has.push(has);
            if has > 0 && has < 4 { hall.plates[has - 1].push(i); }
            if letter == "@" { hall.begin = i; }
            if letter == "X" { hall.exit = i; }
            if letter == "," { hall.bit.push(4 << crusts); crusts += 1; } else { hall.bit.push(0); }
        }
        where.push(line);
    }
    for at in hall.at { let r = at[0]; let c = at[1]; hall.nb.push([where[r - 1][c], where[r][c + 1], where[r + 1][c], where[r][c - 1]]); }
    hall
}
fn first() { let at = [0, 0]; for i in 0..this.recs.len() { at.push(this.begin); at.push(0); } at }
fn stands(at, q) { let i = 2; while i < at.len() { if at[i] == q { return true; } i += 2; } false }
fn gone(at, q) { this.kind[q] == 9 && (at[1] & this.bit[q]) != 0 }
// Whether nobody can go onto a square now. A goo in a doorway keeps it open
fn shut(at, q) {
    let k = this.kind[q];
    if k == 0 { return false; }
    if k == 9 { return (at[1] & this.bit[q]) != 0; }
    if k == 4 { return (at[1] & 1) == 0; }
    let shut = false;
    if k < 4 { for p in this.plates[k - 1] { if !this.stands(at, p) { shut = true; break; } } }
    else if k == 5 { shut = (at[1] & 2) == 0; } else if k == 6 { shut = (at[1] & 2) != 0; }
    else if k == 7 { shut = at[0] < this.bell; } else { shut = at[0] >= this.bell; }
    shut && !this.stands(at, q)
}
// A moment later, when the free ones do `way`, and `way2` for the second of two
fn tick(at, way) { this.tick(at, way, 4) }
fn tick(at, way, way2) {
    let to = at; let b = at[1]; let n = this.recs.len(); let free = 0;
    for k in 0..n {
        let i = 2 + k * 2; let rec = this.recs[k]; let w = 4; let done = false;
        if rec != () && at[i + 1] < rec.len() { w = rec[at[i + 1]]; done = true; }
        else if rec == () || k == this.loose { w = if free == 0 { way } else { way2 }; free += 1; }
        if w < 4 {
            let q = this.nb[at[i]][w];
            if q >= 0 && (this.kind[q] == 0 || !this.shut(at, q) || (this.dream && k == n - 1 && this.kind[q] < 9)) { to[i] = q; } else { done = false; }
        }
        if done { to[i + 1] = at[i + 1] + 1; }
    }
    for k in 0..n {
        let i = 2 + k * 2; let q = to[i];
        if q != at[i] {
            let has = this.has[q];
            if has == 4 { b |= 1; } else if has == 5 { b ^= 2; }
            if this.kind[at[i]] == 9 && !this.stands(to, at[i]) { b |= this.bit[at[i]]; }
        }
    }
    to[0] = at[0] + 1; to[1] = b;
    to
}
// What can be done from how things stand, for the search: the steps of whoever is free
fn steps_from(at) {
    let n = this.recs.len(); let last = 2 + (n - 1) * 2;
    if at[last] == this.exit { return true; }
    let loose = this.loose; let two = loose >= 0 && this.recs[loose] != () && loose < n - 1;
    let ways = this.open_ways(at, last);
    let all = [];
    if two {
        let i = 2 + loose * 2; let free = at[i + 1] >= this.recs[loose].len();
        let others = if free { this.open_ways(at, i) } else { [4] };
        for a in others { for b in ways {
            let to = if free { this.tick(at, a, b) } else { this.tick(at, b) };
            to[0] = min(to[0], this.cap);
            all.push(["urdl.".sub_string(a, 1) + "urdl.".sub_string(b, 1), to]);
        } }
        return all;
    }
    for a in ways { let to = this.tick(at, a); to[0] = min(to[0], this.cap); all.push(["urdl.".sub_string(a, 1), to]); }
    all
}
fn open_ways(at, i) { let all = [4]; let nb = this.nb[at[i]]; for w in 0..4 { if nb[w] >= 0 && !this.shut(at, nb[w]) { all.push(w); } } all }
