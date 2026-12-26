// Hold the Bridge. You stand on a bridge, and a crowd of red goos walks at you down the middle. Every goo you see throws its own
// berry, straight ahead from where it stands. Whoever of the crowd gets to you jumps on your goos, one for one, whatever hat it wears,
// and only when nobody is left do you lose. Behind you is a wall, where whoever got past turns round. On each side is a lane with signs, shut by a gate that swings on its post.
//
// `x` is where you are, from -2.6 to 2.6, and everything else has `at`, how far ahead of you it is. The gates hang at line().
// `packs` is the crowd: half a row each, #{ side, kind, at, x, cells, left }, where `cells` has what each of its four goos can still take,
// and `x` is its middle. Side 0 is the left half of the middle lane, and 1 the right. Each half walks by itself, so a gate that's
// turned holds back only its own. `queue` has those still to come on each side, as [kind, cells, room before it].
// A captain is a pack with `hp` and no cells. So is the king, who fills both halves: he's in side 0, with a "k" in side 1 for his place.
//
// `sides` are the two gates: #{ hp, most, hold, holds, open, turn, words, next, boards }. `hp` is what it still takes to turn it, and
// `hold` how long it still stands up to the crowd once it's turned. `boards` are the signs behind it: #{ at, what, n, fill }.
//
// A level (in `stands`, or from make()) has the crowd in words:
//   r8 is eight rows, .4 is four steps of room, C is a captain, and K is the bridge's king. B is a barrel and F a cage with friends.
//   r walks and q is quick, and one berry pops them. A hat has to be knocked off first: b (a beanie) takes two berries in all, a (a
//   helmet) three, and t (a top hat) four. s has three with shields on one side, which take five.
//   After the number may be who is missing: l only the left half, g only the right half, m the middle, e the two edges, and o every other one.
// `left` and `right` are the gates: "8/20 1 1 2" takes 8 berries to turn, stands up to 20 pushes, and has signs with +1, +1, and +2
// behind it, over and over. A sign may be a number, or big:8 (bigger berries for 8 seconds), slow:6, boom:10 (pops the ten closest packs), or
// double. A number below 0 is red, and takes goos. Berries make every sign with a number better. `pace` is how fast they walk, which is
// what makes a stand hard, `captain` what one takes, and `king` what the king takes.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#1b1840d8" } }
fn journey() {
    let pages = []; for b in content("bridges") { pages.push(b.name); }
    #{ pages: pages, each: 8, names: "stands", called: "Stand", wild: "Long Night", more: "Long Nights", daily: false, back: "Back" }
}

// How much of all the goos you ever had may be lost for three stars, and for two. Going on after losing them all is worth one
fn star_lines() { [0.15, 0.35] }
// How many goos are drawn. With more, some stand for two, and then for three, and wear something that says so
fn most_shown() { 40 }

fn start(puzzle) {
    let game = #{
        trek: new_trek(), per: journey().each, launch: (), charge: (), told: [], talk: [], said: 0, stick: (), pull: [0.0, 0.0], phase: "run", time: 0.0, wait: 0.0, bridge: 0,
        x: 0.0, to: 0.0, from: (), goos: 5, had: 5, lost: 0, stars: 0, helped: false, harder: 1.0, lost_at: 0,
        packs: [], far: [[], []], drift: [0.0, 0.0], trains: [(), ()], places: [], turns: 0, fronts: -1, red: false, newly: 0.0, arch: (), arches: 0.0, helpers: [], lobs: [], blasts: [], fold: 0.0, tip: "", tip_for: 0.0, loose: false, cheer: 0.0, dash: 9.0, dashing: 0, queue: [[], []], all: 1, sides: [], leaps: [], shots: [], front: [], threw: [], thrower: 0, load: 0.0, brain: (),
        big: 0.0, slow: 0.0, cold: 0.0, king_hp: 0, king_at: 99.0, king_on: 0, blow: (), rest: 3.0, dizzy: 0.0, hurt: 0.0,
        pace: 1.0, captain: 30.0, rush: 0.2, ends: [0.0, 0.0], firsts: [16.0, 16.0], surge: 0.0, bold: 0.0, waves: 0, boost: 0.0, ouch: 0.0, flung: [], count: 5.0, runs: [], news: [0, 0.0], dealt: 0.0, deal: 0.0, title: 0.0, rung: 0.0, tap: 0.0
    };
    game.begin(1);
    game
}

/* ---- Levels ---- */

fn lane_x() { 2.35 }
fn reach() { 2.6 }
// Where the gates hang, how far apart those in a row stand, and how far apart the rows are
fn line() { 7.0 }
fn step() { 0.37 }
fn gap() { 0.52 }
// The lane a place is in: 0 the left signs, 1 the crowd, 2 the right signs
fn lane_of(x) { if x < -1.55 { 0 } else if x > 1.55 { 2 } else { 1 } }
// The bridge has 18 columns, and in the middle lane the crowd walks in those from 5 to 12
fn bin_of(x) { limit(((x + 3.145) / 0.37).round(), 0.0, 17.0).to_int() }
fn bin_x(b) { b * 0.37 - 3.145 }

// What each goo of a row takes, as its left four and its right four
fn cells_of(kind, pattern, turn) {
    let halves = [[], []];
    for i in 0..8 {
        let on = switch pattern { "l" => i < 4, "g" => i > 3, "m" => i > 1 && i < 6, "e" => i < 2 || i > 5, "o" => i % 2 == turn % 2, _ => true };
        // (Shields go to one side and then to the other)
        let shield = kind == "s" && if turn % 2 == 0 { i < 3 } else { i > 4 };
        halves[i / 4].push(if !on { 0 } else if shield { 5 } else { switch kind { "b" => 2, "a" => 3, "t" => 4, _ => 1 } });
    }
    halves
}

// The words of a crowd, as what's to come on each side
fn queue_of(words) {
    let all = [[], []]; let room = 0.0; let turn = 0;
    for word in words.split(" ") {
        if word == "" { continue; }
        let kind = word[0].to_string();
        if kind == "." { room = parse_float(word.sub_string(1)); continue; }
        if kind == "K" { all[0].push(["K", [], room + 2.6]); all[1].push(["k", [], room + 2.6]); room = 1.6; continue; }
        // (Captains take turns at being on the left and on the right)
        if kind == "C" { all[turn % 2].push(["C", [], room + 1.2]); turn += 1; room = 0.7; continue; }
        if is_thing(kind) { all[turn % 2].push([kind, [], room + 0.7]); turn += 1; room = 0.5; continue; }
        let last = word[word.len() - 1].to_string(); let pattern = if "lgmeo".contains(last) { last } else { "" };
        let many = parse_int(word.sub_string(1, word.len() - 1 - pattern.len()));
        for i in 0..many {
            turn += 1; let halves = cells_of(kind, pattern, turn);
            for s in 0..2 { if halves[s].some(|c| c > 0) { all[s].push([kind, halves[s], if i == 0 { room } else { 0.0 }]); } }
        }
        room = 0.0;
    }
    all
}

// A side lane from its words, or one with no gate when there are none
fn side_of(words) {
    if words == () || words == "" { return #{ none: true, hp: 0.0, most: 1.0, hold: 0.0, holds: 1.0, open: false, turn: 0.0, words: [], next: 0, boards: [] }; }
    let parts = words.split(" "); let gate = parts[0].split("/"); let hp = parse_float(gate[0]); let holds = parse_float(gate[1]);
    #{ none: false, hp: hp, most: hp, hold: 0.0, holds: holds, open: false, turn: 0.0, words: parts.extract(1), next: 0, boards: [] }
}

// A level of the long nights: one of `nights`, which are later stands seen in a mirror, with groups that changed places, on any of the bridges.
// (Each was tried by players of every kind, so none is far harder than the one before it. They come one after another, so it's long until one is back)
fn make(plan) {
    let some = []; for one in content("nights") { if (one.king != ()) == plan.king { some.push(one); } }
    let one = some[plan.number % some.len()]; one.bridge = random(4); one
}

fn begin(n) {
    let plan = make_level(n);
    // (Each time a level is lost, the crowd walks a little slower, until it's won)
    if this.lost_at != 0 && this.lost_at != n { this.harder = 1.0; this.lost_at = 0; }
    this.bridge = plan.bridge ?? min(trek_page(n), 3);
    this.phase = "run"; this.wait = 0.0; this.helped = false; this.stars = 0;
    this.x = 0.0; this.to = 0.0; this.from = (); this.goos = plan.goos ?? 5; this.had = this.goos; this.lost = 0; this.load = 0.0; this.thrower = 0; this.threw = [];
    for i in 0..most_shown() { this.threw.push(-1.0); }
    this.pace = (plan.pace ?? 1) * this.harder; this.captain = (plan.captain ?? 30) * 1.0;
    this.queue = queue_of(plan.crowd ?? ""); this.all = this.queue[0].len() + this.queue[1].len(); this.launch = if plan.launch != () { this.launch_from(plan) } else { () }; this.charge = if plan.charge != () { this.charge_from(plan) } else { () }; if this.launch != () { this.all = launch_total(this.launch); } if this.charge != () { this.all = this.charge.all.to_int(); } this.packs = []; this.far = [[], []]; this.drift = [0.0, 0.0]; this.trains = [(), ()]; this.leaps = []; this.shots = [];
    this.sides = [side_of(plan.left), side_of(plan.right)]; for s in 0..2 { this.more_boards(s); }
    // (The farther you've come, the faster they run when they're far away)
    this.rush = 0.2 + (plan.old ?? 24) * 0.006; this.surge = 0.0; this.bold = 0.0; this.helpers = []; this.lobs = []; this.blasts = []; this.fold = 0.0; this.newly = 7.0; this.arch = (); this.arches = (plan.arch ?? 0) * 1.0; if this.arches > 0.0 { this.raise_arch(this.arches); }
    this.waves = 0; this.tip = ""; this.tip_for = 9.0; this.cheer = 0.0; this.dash = if n == 1 { 20.0 } else { 7.0 }; this.dashing = 0;
    this.big = 0.0; this.slow = 0.0; this.cold = 0.0; this.boost = 0.0; this.ouch = 0.0; this.flung = []; this.count = this.goos * 1.0; this.runs = []; this.news = [0, 0.0]; this.dealt = 0.0; this.deal = 0.0; this.title = 2.6; this.rung = 0.0;
    this.king_hp = (plan.king ?? 0) * 1.0; this.king_at = 99.0; this.king_on = 0; this.blow = (); this.rest = 3.0; this.dizzy = 0.0; this.hurt = 0.0;
    // (The first are far enough away to look around)
    this.ends = [0.0, 0.0]; this.firsts = [16.0, 16.0]; this.fill_up(); this.come_near(); this.find_front();
    if n <= trek_last() { this.tell("s" + n); }
}

// (A game kept from before every goo threw its own berry begins its stand again, with the stars it has)
fn catch_up() {
    if this.per != journey().each { this.renumber(); }
    if this.sides != () && this.packs != () && this.helpers != () { return; }
    let fresh = start(()); let trek = this.trek; let told = this.told ?? []; let talk = this.talk ?? []; let said = this.said ?? 0;
    this.clear(); this.mixin(fresh); this.trek = trek; this.told = told; this.begin(max(trek.level, 1)); this.talk = talk; this.said = said;
}

// Half rows come in from the far end of the bridge as there's room for them. `ends` is where the last on each side is. The far ones,
// in `far`, walk as one: each is where its `at` says less the `drift` of its side, so however many there are, only two numbers change
fn fill_up() {
    let begun = this.queue[0].len() + this.queue[1].len() == this.all;
    for s in 0..2 {
        if this.queue[s].len() == 0 || this.ends[s] >= 33.0 { continue; }
        let last = max(this.ends[s], if begun { 14.0 } else { 14.0 }); let drift = this.drift[s];
        while this.queue[s].len() > 0 && last < 33.0 {
            let next = this.queue[s].remove(0); let at = last + gap() + next[2]; last = at;
            switch next[0] {
                "K" => { last = max(at, 22.0); this.far[s].push(#{ side: 0, kind: "K", at: last + drift, x: 0.0, hp: this.king_hp, most: this.king_hp, left: 1 }); }
                "k" => { this.far[s].push(#{ side: 1, kind: "k", at: at + drift, x: 0.0, left: 1 }); }
                "B" | "F" => { let hp = this.captain * if next[0] == "B" { 0.4 } else { 0.8 }; this.far[s].push(#{ side: s, kind: next[0], at: at + drift, x: s * 1.4 - 0.7, hp: hp, most: hp, n: 2 + (this.captain / 20.0).to_int(), left: 1 }); last += 0.4; }
                "C" => { this.far[s].push(#{ side: s, kind: "C", at: at + drift, x: s * 1.4 - 0.7, hp: this.captain, most: this.captain, left: 1 }); last += 0.7; }
                _ => { let left = 0; for c in next[1] { if c > 0 { left += 1; } } this.far[s].push(#{ side: s, kind: next[0], at: at + drift, x: s * 1.48 - 0.74, v: speed_of(next[0]), cells: next[1], left: left }); }
            }
        }
        this.ends[s] = last; this.trains[s] = ();
    }
}
// The first of the far ones join those who walk by themselves, before a berry or a gate can matter to them
fn come_near() {
    let many = [0, 0]; for r in 0..this.packs.len() { many[this.packs[r].side] += 1; }
    for s in 0..2 {
        while this.far[s].len() > 0 {
            let at = this.far[s][0].at - this.drift[s]; if at > line() + 2.5 && many[s] >= 6 && !(at < 27.0 && is_big(this.far[s][0].kind)) { break; }
            let one = this.far[s].remove(0); one.at = at; this.trains[s] = (); many[s] += 1; if one.kind == "K" { this.king_on = 1; this.king_at = at; } this.packs.push(one);
        }
    }
}
// The far ones as they're drawn: up to four rows alike, one behind another, are one piece, #{ at, kind, look, many }
fn trains_of(far) {
    let all = []; let was = ();
    for one in far {
        if was != () && was.many < 4 && one.kind == was.kind && one.cells == was.cells && abs(one.at - was.last - gap()) < 0.01 { was.many += 1; was.last = one.at; all[all.len() - 1] = was; continue; }
        was = #{ at: one.at, last: one.at, kind: one.kind, cells: one.cells, x: one.x, many: 1, look: if one.cells == () { () } else { look_of_pack(one.kind, one.cells) } }; all.push(was);
    }
    all
}
fn still_to_come() { if this.charge != () { return max((this.charge.all - this.charge.d).to_int(), 0); } if this.launch != () { return launch_total(this.launch); } this.queue[0].len() + this.queue[1].len() + this.far[0].len() + this.far[1].len() + this.packs.len() }

// Signs keep coming on both sides, the left ones closer together
fn more_boards(s) {
    if this.sides[s].none { return; }
    let room = if s == 0 { 4.2 } else { 6.0 };
    loop {
        let many = this.sides[s].boards.len(); let at = if many == 0 { line() + 1.3 } else { this.sides[s].boards[many - 1].at + room };
        if at > 30.0 { return; }
        let k = this.sides[s].next; this.sides[s].next += 1; let words = this.sides[s].words; let word = words[k % words.len()].split(":"); if word[0] == "double" && k >= words.len() { continue; }
        let first = word[0][0]; let number = "-0123456789".contains(first);
        this.sides[s].boards.push(#{ at: at, what: if number { "goos" } else { word[0] }, n: if number { parse_int(word[0]) } else if word.len() > 1 { parse_int(word[1]) } else { 2 }, fill: 0, more: 0 });
    }
}

/* ---- Buttons ---- */

fn lost_buttons() { [["up", "Go on", "Go on from here with more goos, for one star"], ["again", "Again", "Try this stand again"], ["map", "Map"]] }
fn map_button() { #{ id: "map", x: 0.86, y: 0.022, w: 0.11, h: 0.11, label: "Map of the bridges" } }
fn spots() {
    this.catch_up();
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "run" { return [map_button()]; }
    if this.wait > 0.0 { return []; }
    if this.phase == "won" { this.trek_end_spots() } else { card_spots(lost_buttons()) }
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    this.from = ();
    if id == "up" { sound("tap"); this.carry_on(); return "keep"; }
    this.trek_spot(id)
}

fn on_press(x, y) { if this.phase != "run" || this.on_map() || this.talking() { return false; } this.from = [x, this.to]; "keep" }
fn on_move(x, y) {
    if this.from == () { return false; }
    this.to = limit(this.from[1] + (x - this.from[0]) * 7.6, -reach(), reach());
    // (A finger that went too far is followed back at once)
    this.from = [x, this.to];
    "keep"
}
fn on_release(x, y) { this.from = (); "keep" }
fn on_key(key) {
    if this.talk_key(key) { return "keep"; }
    if this.on_map() { return this.trek_key(key); }
    if this.phase == "run" { if key == "m" { return this.on_spot("map"); } return ["ArrowLeft", "ArrowRight", "a", "d"].contains(key); }
    if this.wait > 0.0 { return false; }
    if this.phase == "won" { return this.trek_key(key); }
    let id = if key == " " || key == "Enter" { "up" } else if key == "r" { "again" } else if key == "m" { "map" } else { "" };
    if id == "" { false } else { this.on_spot(id) }
}

// On from where the last goo fell: about half of all who ever joined come back, and the crowd has to walk up again
fn carry_on() {
    this.helped = true; this.phase = "run"; this.wait = 0.0; this.from = (); this.blow = (); this.rest = 3.0; this.leaps = []; this.count = 0.0;
    let more = max(this.had * 2 / 5, 12); this.goos = more; this.had += more; if this.launch != () { this.launch_back(); } else if this.charge != () { this.charge_back(); } else { this.push_back(13.0); } this.big = 6.0; this.boost = 0.7;
    this.news = [more, 1.4]; sound("friend");
}

/* ---- The crowd ---- */

// Nobody of the crowd stays closer than this
fn push_back(room) {
    for s in 0..2 {
        let first = 99.0; for r in 0..this.packs.len() { if this.packs[r].side == s { first = min(first, this.packs[r].at); } }
        if first >= room { continue; }
        this.drift[s] -= room - first; this.ends[s] += room - first;
        for r in 0..this.packs.len() { if this.packs[r].side == s { let kind = this.packs[r].kind; this.packs[r].at += room - first; this.packs[r].x = if kind == "K" || kind == "k" { 0.0 } else if kind == "C" { s * 1.4 - 0.7 } else { s * 1.48 - 0.74 }; } }
    }
    if this.king_on == 1 { for r in 0..this.packs.len() { if this.packs[r].kind == "K" { this.king_at = this.packs[r].at; } } }
}
fn burst_at(x, up, at, color, many) { if this.pops > 7 { return; } this.pops += 1; this.look(); let spot = on_screen(x, up, -at); if spot != () { burst(spot.x, spot.y, color, many); } }
fn say_at(words, x, up, at, size, color) { this.look(); rise_at(words, x, up, -at, size, color); }
// A captain or the king: somebody with a number, and not a pack
fn is_big(kind) { kind == "K" || kind == "C" }
// Where the first of a pack's four stands
fn first_bin(x) { bin_of(x - 0.555) }

// `front` is the closest pack with somebody in each column, or -1, and `ats` how far away it is. Before the gates each side is
// in order and has four columns of its own, so once those are taken there's no need to look at the rest
fn nobody(what) { [what, what, what, what, what, what, what, what, what, what, what, what, what, what, what, what, what, what] }
fn find_front() {
    let front = nobody(-1); let ats = nobody(99.0); let need = [4, 4]; let line = line() - 0.4;
    for r in 0..this.packs.len() {
        let at = this.packs[r].at; let s = this.packs[r].side; if at > line && need[s] == 0 { continue; }
        let kind = this.packs[r].kind; if kind == "k" || this.packs[r].left <= 0 { continue; }
        if has_number(kind) { let w = half_wide(kind); let x = this.packs[r].x; for b in bin_of(x - w)..=bin_of(x + w) { if at < ats[b] { ats[b] = at; front[b] = r; } } if at > line { need[s] = 0; } continue; }
        let b = first_bin(this.packs[r].x); let mine = 0; let cells = this.packs[r].cells;
        for c in cells { if b < 18 { if c > 0 && at < ats[b] { if ats[b] == 99.0 && at > line { need[s] -= 1; } ats[b] = at; front[b] = r; } } b += 1; }
    }
    this.front = front; this.ats = ats;
}
// The next in a column whose first is gone
fn next_front(b) {
    let best = -1; let least = 99.0;
    for r in 0..this.packs.len() {
        let at = this.packs[r].at; if at >= least || this.packs[r].left <= 0 { continue; }
        let kind = this.packs[r].kind; if kind == "k" { continue; }
        if has_number(kind) { if abs(this.packs[r].x - bin_x(b)) > half_wide(kind) + 0.18 { continue; } }
        else { let c = b - first_bin(this.packs[r].x); if c < 0 || c > 3 || this.packs[r].cells[c] <= 0 { continue; } }
        least = at; best = r;
    }
    this.front[b] = best; this.ats[b] = least;
}

// A berry meets whoever is first in its column. Each one it stands for loses a hat or pops, and what's left of it flies on
fn hit_pack(r, b, power) {
    let at = this.packs[r].at; let kind = this.packs[r].kind;
    if has_number(kind) {
        let king = kind == "K"; let does = if king && this.dizzy > 0.0 { power * 2 } else { power }; let x = bin_x(b); this.hurt = 0.12;
        this.packs[r].hp -= does; this.dealt += does; if at > line() { this.bold = max(this.bold - 0.09, 0.0); } this.burst_at(x, 0.8, at - 0.8, "star", 3); this.ring("clank");
        // (What the berries took goes up as a number, a few times a second)
        if this.deal <= 0.0 { this.say_at("-" + max(this.dealt.round().to_int(), 1), x, 1.5, at - 0.8, 0.055, if king && this.dizzy > 0.0 { "gold" } else { "light" }); this.dealt = 0.0; this.deal = 0.3; }
        if this.packs[r].hp <= 0.0 { this.number_gone(r); this.find_front(); }
        return 0;
    }
    if at > line() - 0.2 { this.bold = max(this.bold - 0.09, 0.0); }
    let first = first_bin(this.packs[r].x); let c = b - first; let had = this.packs[r].cells[c]; let took = min(had, power); let x = this.packs[r].x - 0.555 + c * 0.37;
    this.packs[r].cells[c] = had - took; this.packs[r].look = ();
    if took < had {
        // The hat flies off with the last knock before the pop, and any knock before that rings and sparks
        let off = had - took == 1; this.burst_at(x, 0.7, at, "star", if off { 5 } else { 3 });
        if off { this.fling(x, at, if kind == "s" { "shield" } else { kind }); }
        this.ring(if off { "hat" } else { "clank" }); return 0;
    }
    this.packs[r].left -= 1; this.fling(x, at, "goo"); this.ring("pop"); this.burst_at(x, 0.4, at, "foe", 5);
    this.next_front(b);
    power - took
}

// The sound of a hit, at most fifteen times a second however many there are
fn ring(name) { if this.time >= this.rung { this.rung = this.time + 0.066; sound(name); } }

// One that's popped flies off, tumbling, and so does a hat
fn fling(x, at, what) { if this.flung.len() < 24 { this.flung.push(#{ x: x, at: at, what: what, t: 0.0, way: (luck(at * 31.0 + x * 7.0) - 0.5) * 5.0 }); } }

fn captain_falls(r) {
    let at = this.packs[r].at; let x = this.packs[r].x; this.packs[r].left = 0; shake(0.35); sound("good"); this.dealt = 0.0;
    this.burst_at(x, 0.9, at, "foe", 26); this.burst_at(x, 0.9, at, "gold", 12); this.say_at("Captain down!", 0.0, 1.8, at, 0.08, "gold");
}
fn king_falls(r) {
    this.burst_at(this.packs[r].x, 1.2, this.packs[r].at, this.bridge_now().king, 40); this.packs[r].left = 0; this.blow = (); this.dizzy = 0.0; this.king_on = 2;
    for i in 0..this.packs.len() { if this.packs[i].kind == "k" { this.packs[i].left = 0; } }
    shake(0.6); sound("win"); fireworks(["gold", "goo", "foe", "gold"], 0.45);
}

// How wide your goos stand, from their middle to their edge
fn squad_wide() { squad_close(min(this.goos, most_shown())) * sqrt(min(this.goos, most_shown()) * 1.0) }
fn squad_close(many) { if many < 8 { 0.31 } else { 0.31 - min(many - 8, 32) * 0.0033 } }
// How many berries each goo throws a second
fn rate() { 1.3 }
fn squad_place(i, close) { let a = i * 2.39996; let r = close * sqrt(i * 1.0); [sin(a) * r, cos(a) * r] }

// The crowd walks quicker and quicker through a stand, as there are more of you
fn press() { (1.75 - this.still_to_come() * 1.0 / this.all) * (1.0 + this.bold * bolder()) }
// While no berries land beyond the gates the crowd gets bolder, in seven seconds, until it runs. A few hits calm it down
fn bolder() { 0.9 }
fn speed_of(kind) { switch kind { "q" => 1.6, "K" => 0.5, "C" => 0.8, "s" => 0.85, _ => 0.95 } }

// Everybody walks: down the middle, past the gates, and then at you, wherever you are. A gate that's turned holds its half back
fn walk(seconds) {
    let left = this.still_to_come() * 1.0 / this.all; this.surge = max(this.surge - seconds, 0.0);
    if this.waves < 3 && this.surge <= 0.0 && left < [0.75, 0.48, 0.2][this.waves] { this.waves += 1; this.surge = 4.0; if this.arches > 0.0 && this.arch == () && this.waves > 1 { this.arches *= 1.3; this.raise_arch(this.arches); } shake(0.35); sound("horn"); rise(if this.waves == 3 { "Last rush!" } else { "Here they come!" }, 0.5, 0.42, 0.095, "bad"); }
    this.bold = if this.packs.len() == 0 { 0.0 } else { min(this.bold + seconds / 7.0, 1.0) };
    let slow = (if this.slow > 0.0 { 0.3 } else { 1.0 }) * (if this.cheer > 0.0 { 0.3 } else { 1.0 }) * (if this.surge > 0.0 { 1.4 } else { 1.0 }) * this.press();
    // Far away they run, so there's never long to wait
    let rush = this.rush; let runs = []; for f in this.firsts { runs.push(slow * min(1.0 + max(f - 9.0, 0.0) * rush, 3.6)); }
    let before = [-9.0, -9.0]; let push = [0.0, 0.0]; let line = line(); let wide = this.squad_wide(); let touch = wide + 0.55; let me = this.x;
    let shut = [this.sides[0].turn > 0.5, this.sides[1].turn > 0.5]; let r = 0; let chase = 1.2 * seconds * max(this.pace, 0.8) * slow;
    let first = [99.0, 99.0]; let paces = runs.map(|f| f * seconds); paces[0] *= this.pace; paces[1] *= this.pace; let gap = gap(); let far = line + 2.0;
    this.loose = false; let arch = this.arch != ();
    while r < this.packs.len() {
        if this.packs[r].left <= 0 { this.packs.remove(r); continue; }
        let s = this.packs[r].side; let was = this.packs[r].at;
        // (Most are far from the gates, and only walk)
        if was > far { let v = this.packs[r].v; if v != () { let at = max(was - v * paces[s], before[s] + gap); this.packs[r].at = at; before[s] = at; if at < first[s] { first[s] = at; } r += 1; continue; } }
        let kind = this.packs[r].kind; let room = gap;
        // (His other half goes when he has, also when it came later)
        if kind == "k" && this.king_on == 2 { this.packs.remove(r); continue; }
        if kind == "k" { this.packs[r].at = max(was, if this.king_on == 1 { this.king_at } else { was }); if this.king_on == 1 { this.packs[r].at = this.king_at; } this.king_front = before[1]; before[1] = this.packs[r].at + 1.2; r += 1; continue; }
        let big = has_number(kind); let held = false; let floor = if big { wide * 0.6 + 0.5 } else { -1.75 };
        // One who got past you turned round at the wall, and comes from behind
        if this.packs[r].back == true {
            this.loose = true;
            let at = min(was + 1.5 * seconds, -0.1); let x = this.packs[r].x; this.packs[r].at = at; this.packs[r].x = x + limit(limit(me + (s - 0.5) * 0.5, -2.4, 2.4) - x, -2.2 * seconds, 2.2 * seconds);
            if this.jump(r, wide) { this.packs.remove(r); continue; }
            r += 1; continue;
        }
        // One who dashes runs straight on, and turns to you only when it's close
        if this.packs[r].dash == true {
            this.loose = true;
            let at = max(was - dash_speed() * (if this.slow > 0.0 { 0.45 } else { 1.0 }) * seconds, -1.75); let x = this.packs[r].x; this.packs[r].at = at;
            if at < 2.6 { this.packs[r].x = x + limit(limit(me + (s - 0.5) * 0.5, -2.4, 2.4) - x, -6.0 * seconds, 6.0 * seconds); }
            if at < touch && this.jump(r, wide) { this.packs.remove(r); continue; }
            if at <= -1.7 { this.packs[r].back = true; }
            r += 1; continue;
        }
        if big { room = 1.1; }
        if kind == "K" { room = 1.5; floor = max((this.king_front ?? -9.0) + 1.5, floor); if was > line - 0.2 && (shut[0] || shut[1]) { floor = max(floor, line + 1.3); held = true; } }
        else if shut[s] && was > line - 0.2 { floor = line + if big { 0.95 } else { 0.4 }; held = true; }
        let at = max(was - speed_of(kind) * (if big { min(runs[s], 1.6) } else { this.pace * runs[s] }) * seconds, max(before[s] + room, floor));
        this.packs[r].at = at; before[s] = at + if big { 0.6 } else { 0.0 }; if at < first[s] { first[s] = at; }
        if arch && !big && was > arch_at() && at <= arch_at() && this.packs[r].twin != true { this.double_pack(r); }
        if held && at < line + 2.0 { push[s] += if kind == "K" { 30.0 } else if big { 16.0 } else { this.packs[r].left * 1.0 }; if kind == "K" { push[1] += 30.0; } }
        if kind == "K" { this.king_at = at; this.king_acts(seconds, at); }
        // Past the gates they come at you across the whole bridge
        if at < line - 0.4 {
            let side = s * 2 - 1; let to = if kind == "K" { limit(me, -1.0, 1.0) } else { limit(me + side * 0.7, -2.4, 2.4) }; let x = this.packs[r].x;
            this.packs[r].x = x + limit(to - x, -chase, chase);
            if at < touch + if big { 0.5 } else { 0.0 } && this.phase == "run" {
                let x = this.packs[r].x;
                if is_thing(kind) { this.thing_comes(r); } else if big { if abs(x - me) < wide + 1.2 { this.trade(r, seconds); } }
                else {
                    if this.jump(r, wide) { this.packs.remove(r); continue; }
                    if at <= -1.7 { this.packs[r].back = true; }
                    if at < 0.4 { before[s] = -9.0; }
                }
            }
        }
        r += 1;
    }
    // The far ones follow, no closer than there's room for
    for s in 0..2 { if this.far[s].len() > 0 {
        let at = this.far[s][0].at - this.drift[s]; this.drift[s] += limit(at - before[s] - gap, 0.0, (this.far[s][0].v ?? 0.8) * paces[s]);
        before[s] = this.far[s][this.far[s].len() - 1].at - this.drift[s];
    } }
    this.firsts = first; this.ends = before;
    // Those held back push at the gate, until it swings shut again
    // (It creaks back by itself too, so no gate stays open for good)
    for s in 0..2 { if this.sides[s].open && this.sides[s].turn > 0.9 {
        this.sides[s].hold -= (4.0 + min(push[s], 40.0) * 0.45) * seconds;
        if this.sides[s].hold <= 0.0 { this.shut_gate(s); }
    } }
}

// Every few seconds some of the closest run ahead of the rest, more of them for a bigger squad and less often for a small one, and more while nobody throws at them. A turned gate stops its own half
fn dash_speed() { 4.6 }
fn some_dash(seconds) {
    this.dash -= seconds * limit(this.pace, 0.85, 1.4); if this.dash > 0.0 { return; }
    if this.dashing <= 0 { this.dashing = 1 + this.goos / 22 + if this.bold > 0.55 { 1 + this.goos / 40 } else { 0 }; sound("lift"); }
    let line = line(); let from = -1; let least = line + 9.0;
    for r in 0..this.packs.len() {
        let at = this.packs[r].at; if at >= least || at < line - 1.0 || this.packs[r].dash == true || has_number(this.packs[r].kind) || this.packs[r].kind == "k" || this.packs[r].left <= 0 || this.sides[this.packs[r].side].turn > 0.5 { continue; }
        least = at; from = r;
    }
    // (Only two at a time while there are few of you)
    if from >= 0 && this.goos < 14 && this.packs[from].left > 2 {
        let two = this.packs[from]; two.left = 0; two.look = (); this.packs[from].look = ();
        for c in 0..4 { if two.cells[c] > 0 && two.left < 2 { two.left += 1; this.packs[from].cells[c] = 0; this.packs[from].left -= 1; } else { two.cells[c] = 0; } }
        this.packs.insert(from, two);
    }
    if from >= 0 { this.packs[from].dash = true; this.packs[from].v = (); }
    this.dashing -= 1; this.dash = if this.dashing > 0 { 0.22 } else { 3.4 + max(12 - this.goos, 0) * 0.5 };
}

// One of a pack jumps at a time, whoever is close enough to your goos. True when all of them have
fn jump(r, wide) {
    if abs(this.packs[r].at) > wide + 0.55 { return false; }
    let x = this.packs[r].x - 0.555;
    for c in 0..4 {
        let cx = x + c * 0.37; if this.packs[r].cells[c] <= 0 || abs(cx - this.x) > wide + 0.8 { continue; }
        this.leaps.push(#{ x: cx, at: this.packs[r].at, t: 0.0 }); this.packs[r].cells[c] = 0; this.packs[r].look = (); this.packs[r].left -= 1; break;
    }
    this.packs[r].left <= 0
}
// A captain or the king among your goos: they pop one after another, and each takes one off his number
fn trade(r, seconds) {
    let due = (this.packs[r].due ?? 0.0) + 14.0 * seconds; let n = min(due.floor().to_int(), min(this.goos, this.packs[r].hp.ceiling().to_int()));
    this.packs[r].due = due - due.floor(); if n <= 0 { return; }
    this.hurt = 0.12; this.packs[r].hp -= n; this.lose(n); this.burst_at(this.packs[r].x, 0.8, max(this.packs[r].at - 0.7, 0.0), "star", 4);
    if this.packs[r].hp <= 0.0 { this.number_gone(r); }
}

// Whoever jumps lands on somebody, and both pop
fn land_leaps(seconds) {
    let i = 0;
    while i < this.leaps.len() {
        let t = this.leaps[i].t + seconds * 4.5;
        if t < 1.0 { this.leaps[i].t = t; i += 1; continue; }
        this.burst_at(this.x + (this.leaps[i].x - this.x) * 0.4, 0.4, 0.0, "foe", 5); this.lose(1); this.cheer = 0.9; this.leaps.remove(i);
    }
}
fn lose(n) {
    if this.phase != "run" { return; }
    n = min(n, this.goos); if n <= 0 { return; }
    // Some fly off and pop where everybody sees it, more of them for a bigger loss
    let shown = min(this.goos, most_shown()); let close = squad_close(shown);
    for k in 0..min(if n < 6 { n } else { 4 + n / 3 }, 14) {
        let place = squad_place((shown - 1 - k * 3 % shown + shown) % shown, close);
        if this.flung.len() > 40 { this.flung.remove(0); }
        this.flung.push(#{ x: this.x + place[0], at: -place[1], what: "mine", t: 0.0, way: (luck(k * 7 + (this.time * 60.0).to_int()) - 0.5) * 7.0 });
    }
    this.goos -= n; this.lost += n; this.ouch = 0.4; this.ring("splat"); this.burst_at(this.x, 0.4, 0.0, "goo", min(6 + n, 26)); this.tell_news(-n);
    if this.goos > 0 { return; }
    this.phase = "lost"; this.lost_at = this.trek.level; this.harder = max(this.harder * 0.88, 0.5); this.wait = 1.0; this.from = (); this.leaps = []; shake(0.7); sound("lose");
}

/* ---- The gates and the signs ---- */

fn hit_gate(s, power) {
    if this.sides[s].none || this.sides[s].turn > 0.1 { return; }
    this.sides[s].hp -= power; this.ring("clank"); this.burst_at(s * 4.7 - 2.35, 0.6, line() - 0.2, "star", 3);
    if this.sides[s].hp > 0.0 { return; }
    // It swings round, and pushes back whoever is in its way
    this.sides[s].hp = 0.0; this.sides[s].open = true; this.sides[s].hold = this.sides[s].holds; sound("swing"); shake(0.25); this.burst_at(s * 4.7 - 2.35, 0.8, line(), "gold", 14);
    for r in 0..this.packs.len() { if this.packs[r].side == s && this.packs[r].at > line() - 0.9 { this.packs[r].at = max(this.packs[r].at, line() + 0.45); } }
}
// What a gate asks for when it has shut: some seconds of your throws, so there's always time for it. It gets stiff while you stand
// before it, and loosens while you're away
fn gate_asks(s) { max((this.goos * rate() * (if s == 0 { 2.5 } else { 5.0 }) * (1.0 + (this.sides[s].stiff ?? 0.0))).round(), 5.0) }
fn shut_gate(s) {
    this.sides[s].open = false; this.sides[s].hold = 0.0; let asks = this.gate_asks(s); this.sides[s].most = asks; this.sides[s].hp = asks;
    sound("creak"); shake(0.25);
}

// Berries make the closest sign better: a red one turns good, and every other goes up by one, for more berries each time
fn hit_sign(s, i, power) {
    let n = this.sides[s].boards[i].n; let x = s * 4.7 - 2.35; let at = this.sides[s].boards[i].at; this.ring("tick"); this.sides[s].boards[i].glow = this.time + 0.08;
    if this.sides[s].boards[i].what == "double" { return; }
    if n < 0 {
        n += power; if n >= 0 { n = 1; sound("good"); this.burst_at(x, 0.7, at, "good", 14); }
        this.sides[s].boards[i].n = n; return;
    }
    let fill = this.sides[s].boards[i].fill + power; let more = this.sides[s].boards[i].more;
    while fill >= 8 * (1 << min(more, 20)) { fill -= 8 * (1 << min(more, 20)); more += 1; n += 1; }
    this.sides[s].boards[i].more = more;
    this.sides[s].boards[i].n = n; this.sides[s].boards[i].fill = fill;
}

fn move_sides(seconds) {
    for s in 0..2 {
        if this.sides[s].none { continue; }
        this.sides[s].turn = limit(this.sides[s].turn + if this.sides[s].open { 2.6 } else { -3.4 } * seconds, 0.0, 1.0);
        let here = lane_of(this.x) == s * 2; this.sides[s].stiff = limit((this.sides[s].stiff ?? 0.0) + if here { if s == 0 { 0.11 } else { 0.2 } } else { -0.2 } * seconds, 0.0, 3.0);
        // (When you've been away, or have lost many, its number goes down)
        if !this.sides[s].open && !here { let asks = max(this.gate_asks(s), 1.0); if this.sides[s].hp > asks { let hp = max(this.sides[s].hp - max(asks, 10.0) * 0.4 * seconds, asks); this.sides[s].most = max(this.sides[s].most, hp); this.sides[s].hp = hp; } }
        // Signs come down the lane while it's open, and wait behind the gate while it's shut
        let open = this.sides[s].turn > 0.8; let by = 2.7 * seconds; let wait = line() + 1.3; let room = if s == 0 { 4.2 } else { 6.0 };
        for i in 0..this.sides[s].boards.len() {
            let at = this.sides[s].boards[i].at;
            if open || at < line() + 0.3 { this.sides[s].boards[i].at = at - by; } else { this.sides[s].boards[i].at = min(at, max(at - by, wait)); wait += room; }
        }
        if this.sides[s].boards.len() > 0 && this.sides[s].boards[0].at < 0.5 {
            let b = this.sides[s].boards.remove(0);
            if this.touches(s) { this.take(b.what, this.sign_now(b), s * 4.7 - 2.35); }
        }
        this.more_boards(s);
    }
}

// A sign counts for whoever touches it: with any goo, and not only with the middle of them
fn touches(s) { abs(limit(this.x, -reach(), reach()) - (s * 4.84 - 2.42)) < this.squad_wide() + 0.25 + 0.5 }

fn take(what, n, x) {
    switch what {
        "goos" => {
            if n < 0 { shake(0.3); sound("bad"); this.lose(min(-n, this.goos - 1)); this.burst_at(x, 0.6, 0.0, "bad", 14); return; }
            this.join(n, x); return;
        }
        "double" => { this.join(this.goos, x); }
        "flip" => { this.take("goos", n, x); return; }
        "arc" | "ice" | "roll" => { this.hire(what); }
        "drop" => { this.drop_bridge(n); }
        "big" => { this.big = max(this.big, 0.0) + n; this.say_at("Big berries!", 0.0, 1.0, 1.0, 0.075, "gold"); }
        "slow" => { this.slow = max(this.slow, 0.0) + n; this.say_at("Sticky!", 0.0, 1.0, 5.0, 0.09, "gold"); }
        "boom" => {
            // The closest packs go, and whoever has a number loses half of what they had, or an eighth for the king
            let ats = []; for r in 0..this.packs.len() { ats.push(this.packs[r].at); } ats.sort(); let last = if ats.len() > n { ats[n] } else { 99.0 }; let r = 0; let k = 0;
            while r < this.packs.len() {
                if this.packs[r].at >= last { r += 1; continue; }
                k += 1; if k % 2 == 0 { this.burst_at(this.packs[r].x, 0.4, this.packs[r].at, "foe", 12); }
                if this.packs[r].kind == "k" { r += 1; } else if has_number(this.packs[r].kind) { this.packs[r].hp = max(this.packs[r].hp - this.packs[r].most / if this.packs[r].kind == "K" { 8.0 } else { 2.0 }, 1.0); r += 1; } else { this.packs.remove(r); this.fronts = -1; }
            }
            shake(0.6); this.say_at("Boom!", 0.0, 1.5, 6.0, 0.13, "gold");
        }
        _ => {}
    }
    this.boost = 0.7; sound("good"); this.burst_at(x, 0.8, 0.4, "gold", 26);
}
// Whoever joins runs in from the sign, and takes a place
fn join(n, x) {
    for k in 0..min(n, 12) { if this.runs.len() < 24 { this.runs.push(#{ x: x + (luck(k * 5 + this.goos) - 0.5) * 1.1, at: 0.7 + luck(k * 11 + this.goos) * 1.6, t: -k * 0.03 }); } }
    this.goos += n; this.had += n; this.boost = max(this.boost, 0.35); sound("friend"); this.burst_at(x, 0.6, 0.0, "good", 8); this.tell_news(n);
}
// What was gained or lost is said beside the number of goos, added up while it goes on
fn tell_news(n) { if this.news[1] > 0.0 && (this.news[0] > 0) == (n > 0) { n += this.news[0]; } this.news = [n, 1.3]; }

/* ---- Kings: a shadow falls on a lane, and whoever still stands there when he lands loses some goos. One who misses is dizzy, and
   then every hit counts twice. `blow` is #{ left, lanes }. ---- */

fn king_acts(seconds, at) {
    this.dizzy = max(this.dizzy - seconds, 0.0);
    if this.blow == () {
        this.rest -= seconds;
        if this.rest > 0.0 || at > 26.0 { return; }
        let here = lane_of(this.x); let lane = if random(4) > 0 { here } else { random(3) };
        // (The last one strikes two lanes at once, and leaves one)
        let lanes = if this.bridge == 3 { let free = (lane + 1 + random(2)) % 3; [0, 1, 2].filter(|l| l != free) } else { [lane] };
        this.blow = #{ left: if this.bridge == 1 && this.twice == true { 1.15 } else { 1.6 }, lanes: lanes }; sound("lift");
        return;
    }
    this.blow.left -= seconds;
    if this.blow.left > 0.0 { return; }
    let lanes = this.blow.lanes; this.blow = (); shake(0.45); sound("thud");
    // (The second strikes twice in a row)
    this.twice = this.bridge == 1 && this.twice != true; this.rest = if this.twice { 0.35 } else { 3.4 };
    for l in lanes { this.burst_at((l - 1) * lane_x(), 0.2, 0.0, this.bridge_now().king, 16); }
    if lanes.contains(lane_of(this.x)) {
        // (Each goo he lands on takes one off his number too)
        let lost = min(max(this.goos / 5, 2), this.goos); this.lose(lost);
        for r in 0..this.packs.len() { if this.packs[r].kind == "K" { this.packs[r].hp -= lost; if this.packs[r].hp <= 0.0 { this.king_falls(r); } } }
        // (The third leaves you too cold to throw for a moment)
        if this.bridge == 2 { this.cold = 1.6; this.say_at("Brrr!", this.x, 2.4, 0.0, 0.08, "light"); }
        sound("bad");
    } else if this.king_on == 1 { this.dizzy = 2.4; this.say_at("Missed!", 0.0, 3.2, at, 0.09, "gold"); }
}

/* ---- Throws ---- */

// How many goos the one in place `i` stands for: one, until there are more than can be shown
fn stands_for(i) { if i >= this.goos { 0 } else { (this.goos - i - 1) / most_shown() + 1 } }

// Each goo throws in its own time, rate() times a second, from where it stands
fn throw_berries(seconds) {
    if this.cold > 0.0 || this.goos <= 0 { return; }
    let shown = min(this.goos, most_shown()); this.load += shown * seconds * rate(); let close = squad_close(shown);
    while this.load >= 1.0 {
        this.load -= 1.0; this.thrower = (this.thrower + if shown % 17 == 0 { 13 } else { 17 }) % shown; let i = this.thrower; let place = squad_place(i, close); this.threw[i] = this.time;
        let x = limit(this.x + place[0], -3.05, 3.05);
        this.shots.push(#{ x: x, from: x, at: 0.2 - place[1], power: this.stands_for(i) * if this.big > 0.0 { 2 } else { 1 }, aim: -1, lane: -1 });
        if this.time >= this.tap { this.tap = this.time + 0.09; sound("throw"); }
    }
}

// A berry bends, up to two columns, away from an empty column and to whoever is far ahead of the rest. Past the gates it stays in
// its lane. In a side lane it hits the gate, or the closest sign
fn fly(seconds) {
    let ahead = 20.0 * seconds; let aside = 8.0 * seconds; let line = line(); let i = 0;
    while i < this.shots.len() {
        let was = this.shots[i].at; let at = was + ahead; let x = this.shots[i].x; let lane = this.shots[i].lane; let gone = at > 30.0;
        if lane != 0 && lane != 2 {
            let b = this.shots[i].aim;
            if b < 0 || this.front[b] < 0 { b = this.aim_from(x, this.shots[i].from, lane); this.shots[i].aim = b; }
            // (It flies straight, and bends only when it's nearly there)
            if b >= 0 && this.ats[b] - at < 4.0 { x += limit(bin_x(b) - x, -aside, aside); this.shots[i].x = x; }
            let power = this.shots[i].power; b = bin_of(x);
            loop {
                let r = this.front[b]; if r < 0 || power <= 0 { break; }
                if this.ats[b] > at + 0.3 { break; }
                power = this.hit_pack(r, b, power);
            }
            if power > 0 && this.arch != () && was < arch_at() && at >= arch_at() && abs(x) < 1.55 { this.hit_arch(power, x); power = 0; }
            this.shots[i].power = power; if power <= 0 { gone = true; }
            if !gone && at >= line && lane == -1 { lane = lane_of(x); this.shots[i].lane = lane; if lane == 1 { this.shots[i].x = limit(x, -1.42, 1.42); this.shots[i].from = this.shots[i].x; this.shots[i].aim = -1; } }
        }
        if !gone && abs(x) > 1.55 {
            let s = if x < 0.0 { 0 } else { 1 };
            if at > line - 0.1 && this.sides[s].turn < 0.5 && was < line + 0.4 { this.hit_gate(s, this.shots[i].power); gone = true; }
            else { for k in 0..min(this.sides[s].boards.len(), 6) { let b = this.sides[s].boards[k].at; if b > at { break; } if b > max(was - 0.9, 0.7) { this.hit_sign(s, k, this.shots[i].power); gone = true; break; } } }
        }
        if gone { this.shots.remove(i); } else { this.shots[i].at = at; i += 1; }
    }
}
// The column a berry bends to: the closest of those within two columns, but whoever is nearest comes first. -1 when there's nobody
fn aim_from(x, from, lane) {
    let best = -1; let least = 99.0; let line = line(); let here = bin_of(from); let side = abs(x) > 1.55;
    for b in max(here - 2, 0)..=min(here + 2, 17) {
        let r = this.front[b]; if r < 0 { continue; }
        let at = this.ats[b]; if side && at > line - 0.5 { continue; }
        let far = abs(bin_x(b) - x) * 1.5 + at; if far < least { least = far; best = b; }
    }
    best
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.catch_up();
    if demo() {
        if this.demo_trek(seconds, 3, this.phase != "run") { return true; }
        this.brain = [0.0, 0.0];
    }
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return this.trek_ahead(); }
    seconds = min(seconds, 0.05); this.time += seconds; this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "run" { this.count = max(this.count - seconds * 40.0, this.goos * 1.0); if this.phase == "won" { this.trek_ahead(); } return true; }
    if this.brain != () { this.play_well(seconds); }
    let way = (if held("ArrowRight") || held("d") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") || held("a") { 1.0 } else { 0.0 });
    this.to = limit(this.to + way * 5.5 * seconds, -reach(), reach());
    this.x += limit(this.to - this.x, -9.0 * seconds, 9.0 * seconds);
    for name in ["cheer", "fold", "newly", "hurt", "boost", "deal", "title", "cold", "slow", "big", "ouch"] { this[name] = max(this[name] - seconds, 0.0); }
    for i in 0..this.flung.len() { this.flung[i].t += seconds; }
    while this.flung.len() > 0 && this.flung[0].t > 0.6 { this.flung.remove(0); }
    this.pops = 0;
    if this.launch != () { this.turns += 1; this.count_up(seconds); this.step_launch(seconds); return true; }
    if this.charge != () { this.turns += 1; this.count_up(seconds); this.land_leaps(seconds); if this.phase == "run" { this.step_charge(seconds); } return true; }
    this.count_up(seconds); this.move_sides(seconds); this.walk(seconds); this.some_dash(seconds); this.helpers_act(seconds); this.who_falls(seconds); this.land_leaps(seconds);
    if this.phase != "run" { return true; }
    // (Who is in front is looked up in every other frame while nobody is past the gates, and in each after that or when somebody is gone from the list)
    this.turns = (this.turns ?? 0) + 1; let look = this.turns % 2 == 0 || this.packs.len() != this.fronts || this.loose || min(this.firsts[0], this.firsts[1]) < line(); if look { this.fill_up(); this.come_near(); }
    this.throw_berries(seconds); if look || this.packs.len() != this.fronts { this.find_front(); this.fronts = this.packs.len(); } this.fly(seconds);
    if this.leaps.len() == 0 && this.still_to_come() == 0 { this.win(); }
    true
}

// The number under your goos counts to how many there are, so a gain or a loss is seen as it happens. As many are drawn as it says
fn count_up(seconds) {
    let by = this.goos - this.count; this.count += limit(by, -(3.0 + abs(by) * 7.0) * seconds, (3.0 + abs(by) * 7.0) * seconds); this.news[1] = max(this.news[1] - seconds, 0.0);
    let i = 0; while i < this.runs.len() { this.runs[i].t += seconds * 2.6; if this.runs[i].t >= 1.0 { this.runs.remove(i); } else { i += 1; } }
    if this.turns % 8 == 0 { this.red_sign(); this.choose_tip(); } this.tip_for += seconds;
}
// One hint at a time, each long enough to read. The old one goes before the next comes
fn choose_tip() {
    let level = this.trek.level;
    let new_here = if this.newly > 0.0 && level <= trek_last() { content("stands")[level - 1].tip ?? "" } else { "" };
    let next = if new_here != "" { new_here } else if this.red { "Hit it until it turns blue, or step aside" } else if this.bold > 0.7 && level < 6 { "They run while nobody hits them!" }
        else if level < 3 && this.time_in() { ["Slide left and hit the gate", "The right gate hides more"][level - 1] } else { "" };
    if next == this.tip || this.tip_for < if this.tip == "" { 0.4 } else { 1.6 } { return; }
    this.tip = if this.tip == "" { next } else { "" }; this.tip_for = 0.0;
}
// The first red sign says what to do about it
fn red_sign() {
    this.red = false; if this.told.contains("red sign") { return; }
    for k in 0..min(this.sides[0].boards.len(), 4) { let b = this.sides[0].boards[k]; if b.n >= 0 { continue; } if b.at < 1.0 { this.told.push("red sign"); } else if b.at < line() + 2.5 { this.red = true; } }
}

// How many stars it's worth as it is now
fn stars_now() { if this.helped { return 1; } if this.charge != () { return this.charge_stars(); } let part = this.lost * 1.0 / max(this.had, 1); let lines = star_lines(); if part <= lines[0] { 3 } else if part <= lines[1] { 2 } else { 1 } }

fn win() {
    this.phase = "won"; this.count = this.goos * 1.0; this.runs = []; this.wait = 1.3; this.from = (); this.shots = []; this.leaps = [];
    this.stars = this.stars_now(); this.harder = 1.0; this.lost_at = 0;
    this.trek_won(this.stars); sound("win"); shake(0.3); fireworks(["goo", "gold", "good", "gold"], 0.45);
    if this.trek.level != trek_last() { this.tell("w" + this.trek.level); } else { this.tell("end"); }
}

fn finished() { false }
fn status() { if this.phase == "run" { this.trek_name() + ". " + counted(this.goos, "goo") } else { this.trek_name() } }
fn share() {
    if this.phase != "won" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.stars { "⭐" } else { "▫️" }; }
    "Hold the Bridge, " + this.trek_name().to_lower() + "\n" + line + " with " + counted(this.goos, "goo")
}

/* ---- Playing by itself, for a demo and for the tests. `brain` is how long it takes to look up again, and how far off it stands ---- */

fn play_well(seconds) {
    this.look_up = (this.look_up ?? 0.0) - seconds;
    if this.look_up <= 0.0 { this.look_up = max(this.brain[0], 0.1); this.meant = this.best_place() + sin(this.time * 7.0 + (if this.brain.len() > 2 { this.brain[2] } else { 0.0 })) * this.brain[1]; }
    this.to += limit(this.meant - this.to, -6.0 * seconds, 6.0 * seconds);
}
fn best_place() {
    if this.launch != () { return this.best_launch(); } if this.charge != () { return this.best_charge(); }
    let line = line(); let me = this.x; let here = lane_of(this.to);
    if this.blow != () && this.blow.left < 1.35 {
        if this.blow.lanes.contains(here) || this.blow.lanes.contains(lane_of(me)) { for l in [1, 0, 2] { if !this.blow.lanes.contains(l) { return (l - 1) * lane_x(); } } }
        return this.to;
    }
    // How long the closest take to get here, and how long it takes to pop all who are past the gates or nearly
    let does = this.goos * rate() * if this.big > 0.0 { 2.0 } else { 1.0 }; let near = 99.0; let who = 0; let takes = 0.0; let slow = if this.slow > 0.0 { 0.3 } else { 1.0 } * if this.surge > 0.0 { 1.4 } else { 1.0 } * this.press();
    for r in 0..this.packs.len() {
        let kind = this.packs[r].kind; if kind == "k" { continue; } let at = this.packs[r].at;
        if at < line + 2.5 && !(at > line && this.sides[this.packs[r].side].open) { if has_number(kind) { if !is_thing(kind) { takes += this.packs[r].hp; } } else { for c in this.packs[r].cells { takes += c; } } }
        if at < near { near = at; who = r; }
    }
    let time = (near - 1.2 - this.squad_wide()) / (this.pace * slow); let need = takes / does; let calm = time - need;
    let best = 0.0; let most = 0.0;
    if near < 99.0 { best = limit(this.packs[who].x, -reach(), reach()); if near > line - 1.0 { best = limit(best, -0.8, 0.8); } }
    // (A crowd that's got bold is scared off first)
    if this.bold > 0.65 { this.scares = true; } else if this.bold < 0.15 || near < 4.0 { this.scares = false; }
    if this.scares == true { return best; }
    // Is there time for a side lane, and which one brings more?
    for s in 0..2 {
        if this.sides[s].none { continue; }
        let x = s * 4.7 - 2.35; let turn = if this.sides[s].open { 0.0 } else { this.sides[s].hp / does + 0.6 }; let go_there = abs(x - me) / 6.0; let brings = 0.0; let spare = calm + if lane_of(me) == s * 2 { 0.7 } else { 0.0 };
        if turn == 0.0 && spare < 0.6 + go_there { continue; }
        if turn > 0.0 && spare < turn * 0.6 + go_there { continue; }
        for k in 0..min(this.sides[s].boards.len(), 5) {
            let b = this.sides[s].boards[k]; let comes = (b.at - 0.5) / 2.7 + turn; if b.at > line && !this.sides[s].open && this.sides[s].hp / does > 9.0 { break; }
            if comes < go_there { continue; }
            let is_worth = switch b.what { "flip" => b.n * 0.5, "goos" => if b.n < 0 { if -b.n < does * comes * 0.6 { 2.0 } else { -b.n * 1.0 } } else { b.n + sqrt(does * 0.6) }, "double" => this.goos * 1.0, _ => 4.0 + this.goos * 0.3 };
            brings += is_worth / (comes + 1.0);
        }
        // (A turned gate also holds half of them back)
        if turn > 0.0 { brings += this.goos * 0.25 / (turn + 0.5); }
        if lane_of(me) == s * 2 { brings *= 1.3; }
        if brings > most { most = brings; best = x; }
    }
    best
}


/* ---- What some stands have besides. In the crowd, B is a cart with a fizzy barrel, which bursts when its number is gone and takes
   everybody around it along, and F is a cage with friends who'd rather be on your side. `arch` is a jelly arch in the middle that
   doubles every row that walks through it, until you've popped it. A sign may say arc, ice, or roll, for a helper who stays, drop, for the part of
   the bridge behind the gates to fold down for a few seconds, or flip:5, which goes from +5 to -5 and back ---- */

// Whoever has a number in place of hats, and those of them who are only a thing
fn has_number(kind) { kind == "C" || kind == "K" || kind == "B" || kind == "F" }
fn is_thing(kind) { kind == "B" || kind == "F" }
fn half_wide(kind) { switch kind { "K" => 1.1, "C" => 0.62, _ => 0.4 } }

fn thing_done(r) {
    let at = this.packs[r].at; let x = this.packs[r].x; let kind = this.packs[r].kind; this.packs[r].left = 0; this.packs[r].hp = 0.0; this.dealt = 0.0;
    if kind == "B" {
        shake(0.45); sound("boom"); this.burst_at(x, 0.7, at, "fizz", 30); this.burst_at(x, 0.5, at, "foe", 16); this.blasts.push(#{ x: x, at: at, t: 0.0 }); this.say_at("Pop!", x, 1.6, at, 0.1, "gold");
        this.splash(x, at, 1.6, 2.3, 4, 0.34);
    } else {
        // (They were red, and turn blue on the way)
        let n = this.packs[r].n; sound("good"); this.burst_at(x, 0.7, at, "gold", 20); this.say_at("Free!", x, 1.6, at, 0.085, "gold"); this.join(n, x);
        for i in 0..this.runs.len() { if i >= this.runs.len() - min(n, 12) { this.runs[i].at = at; } }
    }
}

// Everybody within `wide` and `long` of a place loses so many hats and heads. Whoever has a number loses a part of what they had
fn splash(x, at, wide, long, power, part) {
    for r in 0..this.packs.len() {
        let there = this.packs[r].at; if abs(there - at) > long || this.packs[r].left <= 0 { continue; }
        let kind = this.packs[r].kind; if kind == "k" { continue; }
        if has_number(kind) {
            if abs(this.packs[r].x - x) > wide + half_wide(kind) { continue; }
            this.packs[r].hp -= this.packs[r].most * part * if kind == "K" { 0.3 } else { 1.0 }; if this.packs[r].hp <= 0.0 { this.number_gone(r); }
            continue;
        }
        let first = this.packs[r].x - 0.555;
        for c in 0..4 {
            let cx = first + c * 0.37; let has = this.packs[r].cells[c]; if has <= 0 || abs(cx - x) > wide { continue; }
            this.packs[r].look = ();
            if has > power { this.packs[r].cells[c] = has - power; } else { this.packs[r].cells[c] = 0; this.packs[r].left -= 1; this.fling(cx, there, "goo"); }
        }
    }
    this.fronts = -1;
}
fn number_gone(r) { switch this.packs[r].kind { "K" => this.king_falls(r), "C" => this.captain_falls(r), _ => this.thing_done(r) } }

// A thing that gets to you: a barrel bursts among your goos, and a cage is wheeled away
fn thing_comes(r) {
    let kind = this.packs[r].kind; let at = this.packs[r].at; let x = this.packs[r].x; this.packs[r].left = 0;
    if kind == "B" { shake(0.5); sound("boom"); this.burst_at(x, 0.5, at, "fizz", 26); this.blasts.push(#{ x: x, at: at, t: 0.0 }); this.lose(min(2 + this.goos / 10, this.goos)); }
    else { this.burst_at(x, 0.5, at, "light", 8); this.say_at("Too late!", x, 1.4, at, 0.07, "light"); }
}

/* ---- The arch ---- */

fn arch_at() { 8.6 }
fn raise_arch(more) { this.arch = #{ hp: this.captain * more, most: this.captain * more, t: 0.0, glow: 0.0 }; }
fn hit_arch(power, x) {
    this.arch.hp -= power; this.arch.glow = this.time + 0.08; this.bold = max(this.bold - 0.09, 0.0); this.ring("tick"); this.burst_at(x, 0.9, arch_at() - 0.2, "bad", 3);
    if this.arch.hp > 0.0 { return; }
    this.arch = (); shake(0.4); sound("good"); this.burst_at(0.0, 1.2, arch_at(), "bad", 34); this.say_at("Arch gone!", 0.0, 1.8, arch_at(), 0.085, "gold");
}
// The pack in place `r` came through: another just like it is right behind
fn double_pack(r) {
    let two = this.packs[r]; this.packs[r].twin = true; two.twin = true; two.at += gap(); this.packs.insert(r + 1, two); this.all += 1; this.fronts = -1; this.arch.glow = this.time + 0.1;
}

/* ---- Helpers. Each has its own time, and does its own thing: one throws a melon over the front rows, one blows cold, and one
   rolls a ball down the middle ---- */

fn helper_every(kind) { switch kind { "arc" => 2.8, "ice" => 7.5, _ => 4.2 } }
fn hire(kind) {
    if this.helpers.some(|h| h.kind == kind) { this.join(6, this.x); return; }
    this.helpers.push(#{ kind: kind, t: 1.0 }); sound("friend"); fireworks(["goo", "gold"], 0.6);
    this.say_at(switch kind { "arc" => "Melon thrower!", "ice" => "Ice blower!", _ => "Ball roller!" }, 0.0, 1.0, 1.0, 0.075, "gold");
}
// (They stand on the bridge's own walls, beside the road)
fn helper_x(i) { [-3.32, 3.32, -3.32][i % 3] }
fn helper_at(i) { [2.6, 2.6, 4.6][i % 3] }
fn helpers_act(seconds) {
    for i in 0..this.helpers.len() {
        this.helpers[i].t -= seconds; if this.helpers[i].t > 0.0 { continue; }
        // (Nothing to do without somebody to do it to)
        let least = 99.0; let x = 0.0; for r in 0..this.packs.len() { let at = this.packs[r].at; if at < least && at > 0.5 && this.packs[r].kind != "k" { least = at; x = this.packs[r].x; } }
        if least > 16.0 { this.helpers[i].t = 0.3; continue; }
        let kind = this.helpers[i].kind; this.helpers[i].t = helper_every(kind);
        switch kind {
            "arc" => { let far = max(least + 0.6, 2.4); this.lobs.push(#{ kind: "arc", x: x, at: far, from: helper_x(i), start: helper_at(i), t: 0.0 }); sound("lift"); }
            "ice" => { this.slow = max(this.slow, 2.2); this.say_at("Brrr!", 0.0, 1.4, 6.0, 0.08, "light"); sound("swing"); }
            _ => { this.lobs.push(#{ kind: "roll", x: limit(x, -1.2, 1.2), at: 0.5, from: helper_x(i), t: 0.0 }); sound("lift"); }
        }
    }
    let i = 0;
    while i < this.lobs.len() {
        let one = this.lobs[i]; one.t += seconds; let done = false;
        if one.kind == "arc" { if one.t >= 0.9 { done = true; sound("thud"); this.burst_at(one.x, 0.4, one.at, "melon", 18); this.splash(one.x, one.at, 1.0, 0.9, 3 + this.goos / 60, 0.1); } }
        else {
            // It rolls over each row once, as far as the end of what can be reached
            let was = one.at; one.at += 11.0 * seconds; this.roll_over(one.x, was, one.at); if one.at > 15.0 { done = true; }
        }
        if done { this.lobs.remove(i); } else { this.lobs[i] = one; i += 1; }
    }
    let i = 0; while i < this.blasts.len() { this.blasts[i].t += seconds * 2.6; if this.blasts[i].t >= 1.0 { this.blasts.remove(i); } else { i += 1; } }
}
fn roll_over(x, from, to) {
    for r in 0..this.packs.len() { let at = this.packs[r].at; if at >= from && at < to { this.splash(x, at, 0.45, 0.01, 2 + this.goos / 80, 0.06); } }
}

/* ---- The part of the bridge that folds down ---- */

fn drop_from() { 7.7 }
fn drop_to() { 10.6 }
fn drop_bridge(n) { this.fold = max(this.fold, 0.0) + n; sound("creak"); shake(0.4); this.say_at("Mind the gap!", 0.0, 1.4, 6.5, 0.085, "gold"); }
fn who_falls(seconds) {
    if this.fold <= 0.0 { return; }
    let fell = false;
    for r in 0..this.packs.len() {
        let at = this.packs[r].at; let kind = this.packs[r].kind; if at < drop_from() || at > drop_to() || kind == "k" || this.packs[r].left <= 0 { continue; }
        // (Whoever is too big for the gap squeezes over it, and that hurts)
        if kind == "K" || kind == "C" { this.packs[r].hp -= this.packs[r].most * 0.12 * seconds; if this.packs[r].hp <= 0.0 { this.number_gone(r); } continue; }
        if kind == "F" { continue; }
        for c in 0..4 { if kind == "B" || this.packs[r].cells[c] > 0 { this.fling(this.packs[r].x - 0.555 + c * 0.37, at, "goo"); } }
        this.packs[r].left = 0; fell = true;
    }
    if fell { this.fronts = -1; this.bold = 0.0; this.ring("splat"); this.burst_at(0.0, -0.3, 9.0, "light", 10); }
}

/* ---- Signs that turn from good to bad and back ---- */

fn flip_good() { (this.time / 1.5).floor().to_int() % 2 == 0 }
// What a sign is worth as it is now
fn sign_now(b) { if b.what == "flip" && !this.flip_good() { -b.n } else { b.n } }

/* ---- Launch stands: a big ladle on wheels sends goos up the bridge, one after another, through signs that make more of them. They
   meet the red crowd out there, one for one. Some of the best signs have a rope across, which snaps when enough goos have pushed at it.
   `launch` is #{ reds, blues, queue, gates, hands, ... }. `reds` are rows in five lanes, #{ c, at, n, foe, quick } (quick ones leap over the others), where `foe` is how many of
   yours fight it now, `blues` are yours on their way, #{ x, at, n }, and `queue` has how many are in each red row still to come. `gates`
   are the three signs across the bridge, #{ x, times, need, push }: what they make of one goo (0 pops it), and how many its rope takes. Every few
   seconds others come up (`hands`). The goos behind the ladle are lost one for one, like on any other stand. ---- */

fn launch_lane(c) { (c - 2) * 1.24 }
fn launch_gate() { 4.8 }
fn launch_slide() { 9.0 }
// How long signs stay up
fn launch_time() { 10.0 }
fn launch_rate() { 5.0 }
// How many berries each goo behind the ladle throws in a second at those who got past the signs
fn launch_throws() { 0.16 }

fn launch_from(plan) {
    let plan_of = plan.launch; let queue = [];
    for word in plan_of.reds.split(" ") {
        let quick = word[0].to_string() == "q"; let parts = (if quick { word.sub_string(1) } else { word }).split("x"); let n = max((parse_int(parts[0]) * (plan.pace ?? 1.0) * this.harder).round().to_int(), 1);
        for k in 0..if parts.len() > 1 { parse_int(parts[1]) } else { 1 } { queue.push(#{ n: n, quick: quick }); }
    }
    let hands = plan_of.hands.split(" | ").map(|hand| hand.split(" "));
    let l = #{ reds: [], blues: [], queue: queue, gates: [], hands: hands, hand: 0, left: 0.0, next: 0.5, came: 0, every: plan_of.every * 1.0, slide: plan_of.slide ?? 0, load: 0.0, kick: 0.0, t: 0.0, up: 0.0, puffs: [], berries: [], arm: 0.0 };
    l.gates = launch_hand(l); l.left = launch_time();
    l
}
// The three signs that are up now. "3" makes three of each goo, "r20:6" six, once its rope has snapped, and "-" pops whoever goes there
fn launch_hand(l) {
    let gates = [];
    for word in l.hands[l.hand % l.hands.len()] {
        let rope = word[0].to_string() == "r"; let parts = if rope { word.sub_string(1).split(":") } else { ["0", if word == "-" { "0" } else { word }] };
        let need = parse_int(parts[0]);
        gates.push(#{ x: gates.len() * 2.1 - 2.1, times: parse_int(parts[1]), need: need, most: max(need, 1), push: 0, glow: 0.0 });
    }
    gates
}
fn launch_total(l) { let n = 0; for q in l.queue { n += q.n; } for r in l.reds { n += r.n; } n }
// Where the sign that slides is
fn launch_slide_x(t) { sin(t * 0.8) * 1.75 }

fn step_launch(seconds) {
    let l = this.launch; l.t += seconds; l.kick = max(l.kick - seconds * 6.0, 0.0); l.up = min(l.up + seconds * 3.0, 1.0); let gate = launch_gate(); let field = if l.slide > 0 { launch_slide() } else { gate };
    // Other signs come up. Whoever still pushed at a rope goes on as they are
    l.left -= seconds;
    if l.left <= 0.0 {
        for g in l.gates { if g.push > 0 { l.blues.push(#{ x: g.x, at: gate + 0.1, n: g.push }); } }
        l.hand += 1; l.gates = launch_hand(l); l.left = launch_time(); l.up = 0.0; sound("lift");
    }
    // The ladle sends one after another
    l.load += seconds * launch_rate();
    while l.load >= 1.0 { l.load -= 1.0; l.kick = 1.0; l.blues.push(#{ x: limit(this.x, -2.9, 2.9), at: 1.9, n: 1 }); this.ring("tick"); }
    // The red rows come, each into another lane: quicker while they're held far away, and slower when they're close to you
    let front = 30.0; for one in l.reds { front = min(front, one.at); } l.next -= seconds * limit(0.45 + front * 0.045, 0.6, 1.7);
    if l.next <= 0.0 && l.queue.len() > 0 && l.reds.len() < 40 { let one = l.queue.remove(0); l.reds.push(#{ c: (l.came * 2 + l.came / 5) % 5, at: 30.0, n: one.n, quick: one.quick, foe: 0, acc: 0.0 }); l.came += 1; l.next += l.every; }
    // Who's in front in each lane
    let fronts = [-1, -1, -1, -1, -1]; for i in 0..l.reds.len() { let c = l.reds[i].c; if fronts[c] < 0 || l.reds[i].at < l.reds[fronts[c]].at { fronts[c] = i; } }

    let i = 0;
    while i < l.blues.len() {
        let b = l.blues[i]; let was = b.at; b.at += seconds * 3.6; let gone = false;
        if was < gate && b.at >= gate {
            let k = if b.x < -1.05 { 0 } else if b.x > 1.05 { 2 } else { 1 };
            if l.gates[k].need > 0 {
                l.gates[k].push += b.n; l.gates[k].glow = l.t + 0.08; gone = true;
                if l.gates[k].push >= l.gates[k].need {
                    // The rope snaps, and all of them run through
                    let all = l.gates[k].push * l.gates[k].times; let x = l.gates[k].x; l.gates[k].push = 0; l.gates[k].need = 0; l.left = max(l.left, 5.0);
                    for e in 0..3 { let n = (all + e) / 3; if n > 0 { l.blues.push(#{ x: x + (e - 1) * 0.62, at: gate + 0.2, n: n }); } }
                    sound("boom"); shake(0.35); this.burst_at(x, 0.7, gate, "gold", 26); this.say_at("Snap!", x, 1.6, gate, 0.1, "gold");
                } else { this.ring("thud"); }
            } else if l.gates[k].times == 0 { gone = true; this.fling(b.x, gate, "mine"); this.ring("splat"); }
            else { b.n *= l.gates[k].times; l.gates[k].glow = l.t + 0.08; }
        }
        if l.slide > 0 && was < field && b.at >= field && abs(b.x - launch_slide_x(l.t)) < 0.85 { b.n *= l.slide; }
        // Past the signs they turn to the closest of the crowd. The quick ones are only met by who runs right at them
        if b.at > field + 0.2 {
            let best = 99.0; let to = b.x;
            for c in 0..5 { let r = fronts[c]; if r < 0 || l.reds[r].quick { continue; } let at = l.reds[r].at; if at < b.at - 0.4 { continue; } let far = at + abs(launch_lane(c) - b.x) * 2.0; if far < best { best = far; to = launch_lane(c); } }
            b.x += limit(to - b.x, -2.4 * seconds, 2.4 * seconds);
        }
        if !gone {
            let c = limit((b.x / 1.24 + 2.0).round().to_int(), 0, 4); let r = fronts[c];
            if r >= 0 && b.at >= l.reds[r].at - 0.75 && was <= l.reds[r].at + 0.3 && abs(b.x - launch_lane(c)) < 0.65 { l.reds[r].foe += b.n; gone = true; }
        }
        // Whoever gets to the far end pops those who still wait there, one for one
        if !gone && b.at > 30.5 {
            gone = true; let n = b.n; while n > 0 && l.queue.len() > 0 { let k = min(n, l.queue[0].n); n -= k; if k == l.queue[0].n { l.queue.remove(0); } else { l.queue[0].n -= k; } }
        }
        if gone { l.blues.remove(i); } else { l.blues[i] = b; i += 1; }
    }

    let speed = 1.5 * (if this.slow > 0.0 { 0.3 } else { 1.0 }) * seconds; let r = 0;
    while r < l.reds.len() {
        let one = l.reds[r];
        // Whoever pushes at a rope fights those who come at them from the other side
        if one.at < gate + 0.7 && one.at > gate - 0.3 { for k in 0..3 { if l.gates[k].push > 0 && abs(l.gates[k].x - launch_lane(one.c)) < 1.1 { one.foe += l.gates[k].push; l.gates[k].push = 0; } } }
        if one.foe > 0 {
            one.acc += seconds * max(12.0, min(one.n, one.foe) * 1.8); let k = min(one.acc.to_int(), min(one.n, one.foe));
            if k > 0 { one.acc -= k; one.n -= k; one.foe -= k; this.ring("tick"); if l.puffs.len() < 24 { l.puffs.push(#{ x: launch_lane(one.c) + (luck(l.t * 97.0) - 0.5) * 0.9, at: one.at - 0.4, t: 0.0 }); } if luck(l.t * 31.0 + r) < 0.3 { this.fling(launch_lane(one.c), one.at, "goo"); } }
            // The line between them moves to whoever has fewer
            one.at += speed * 1.4 * (one.foe - one.n) / max(one.foe + one.n, 1);
        } else {
            let ahead = false; if !one.quick { for o in l.reds { if o.c == one.c && o.at < one.at && o.at > one.at - 1.15 { ahead = true; } } }
            if !ahead { one.at -= speed * if one.quick { 2.1 } else { 1.0 }; }
        }
        l.reds[r] = one; r += 1;
    }
    let r = 0;
    while r < l.reds.len() {
        let one = l.reds[r];
        if one.n <= 0 { if one.foe > 0 { l.blues.push(#{ x: launch_lane(one.c), at: one.at - 0.6, n: one.foe }); } this.burst_at(launch_lane(one.c), 0.4, one.at, "foe", 10); l.reds.remove(r); continue; }
        if one.at < 1.0 { let n = min(one.n, this.goos); this.lose(n); one.n -= n; l.reds[r] = one; if this.phase != "run" { break; } if one.n <= 0 { l.reds.remove(r); continue; } }
        r += 1;
    }
    // Whoever got past the signs has berries thrown at them by the goos behind the ladle, each berry for one of them
    let near = -1; for i in 0..l.reds.len() { if l.reds[i].at < gate + 0.4 && (near < 0 || l.reds[i].at < l.reds[near].at) { near = i; } }
    if near < 0 { l.arm = 0.0; } else {
        l.arm += seconds * this.goos * launch_throws(); let shown = min(this.goos, most_shown());
        while l.arm >= 1.0 { l.arm -= 1.0; let k = (luck(l.t * 53.0 + l.arm) * shown).to_int(); let place = squad_place(k, squad_close(shown)); this.threw[k] = this.time; let x = limit(this.x + place[0], -3.0, 3.0); l.berries.push(#{ x: x, at: -place[1], way: launch_lane(l.reds[near].c) - x }); }
    }
    let i = 0;
    while i < l.berries.len() {
        let b = l.berries[i]; let step = seconds * 13.0; b.at += step; let hit = -1; let most = gate + 1.0;
        for k in 0..l.reds.len() { if l.reds[k].n > 0 && l.reds[k].at < most && l.reds[k].at <= b.at + 0.2 { most = l.reds[k].at; hit = k; } }
        if hit >= 0 { l.reds[hit].n -= 1; this.fling(launch_lane(l.reds[hit].c), l.reds[hit].at, "goo"); this.ring("tick"); }
        if hit >= 0 || b.at > gate + 1.0 { l.berries.remove(i); } else { let to = if near >= 0 { max(l.reds[near].at - b.at, 0.3) } else { 3.0 }; let part = min(step / to, 1.0); b.x += b.way * part; b.way -= b.way * part; l.berries[i] = b; i += 1; }
    }
    let i = 0; while i < l.puffs.len() { l.puffs[i].t += seconds * 2.2; if l.puffs[i].t >= 1.0 { l.puffs.remove(i); } else { i += 1; } }
    this.launch = l;
    if this.phase == "run" && l.reds.len() == 0 && l.queue.len() == 0 { this.win(); }
}
// After help came, the crowd has to walk up again
fn launch_back() { for i in 0..this.launch.reds.len() { this.launch.reds[i].at = max(this.launch.reds[i].at, 14.0); } }

// Where the ladle is best: at whoever got past the signs, or else at the sign that makes most of the goos sent there
fn best_launch() {
    let l = this.launch; let near = launch_gate() + 0.3; let to = (); let front = 30.0;
    for r in l.reds { front = min(front, r.at); if r.at < near && r.foe < r.n { near = r.at; to = launch_lane(r.c); } }
    if to != () { return to; }
    // (Quick ones are met by those who run in their lane)
    for r in l.reds { if r.quick && r.foe < r.n && r.at < 20.0 && r.at > launch_gate() + 1.0 { let x = launch_lane(r.c); let g = l.gates[if x < -1.05 { 0 } else if x > 1.05 { 2 } else { 1 }]; if abs(x - this.to) < 0.9 && g.times > 0 && g.need == 0 { return x; } } }
    let most = 0.0; let best = this.x;
    for g in l.gates {
        let takes = max(g.need - g.push, 0) / launch_rate(); let left = l.left - 0.9;
        let is_worth = if g.need == 0 { g.times * 1.0 } else if takes + 0.5 > left || front < 9.0 { 0.0 } else { let open = max(left - takes, 5.0); g.times * (open + g.need / launch_rate()) / (open + takes) };
        if abs(g.x - this.to) < 0.6 { is_worth *= 1.15; }
        if is_worth > most { most = is_worth; best = g.x; }
    }
    best
}

/* Drawing it */

// Up to twelve goos of a row, four beside each other. A row of more says how many it has
fn launch_row(name, color, many, mood, eyes) {
    if !model(name) { return; }
    for k in 0..many { let row = k / 4; let here = min(many - row * 4, 4); solid_goo(#{ x: (k % 4 - (here - 1) / 2.0) * 0.29 + (row % 2) * 0.06, y: luck(k + 5) * 0.06, z: -row * 0.34, w: 0.4, h: 0.46, turn: (luck(k + 11) - 0.5) * 16.0, color: color, eyes: eyes, mood: mood, wears: if color == "quick" { ["horns"] } else { [] } }); }
    end_model();
}
fn draw_puffs(puffs) {
    if model("puff") { for k in 0..5 { solid_ball(#{ x: (luck(k + 1) - 0.5) * 0.5, y: luck(k + 7) * 0.3, z: (luck(k + 17) - 0.5) * 0.3, size: 0.22 + luck(k + 3) * 0.16, color: "light" }); } end_model(); }
    for p in puffs { solid_model("puff", #{ x: p.x, y: 0.3 + p.t * 0.7, z: -p.at, size: sin((0.2 + p.t * 0.8) * 180.0 * 0.01745) }); }
}
fn launch_shown(n) { min(n, 12) }
fn draw_launch() {
    let l = this.launch; let gate = launch_gate(); let time = this.time;
    for again in 0..2 { for n in 1..=12 { launch_row("reds " + n, "foe", n, "angry", "round"); if n <= 8 { launch_row("quicks " + n, "quick", n, "angry", "slits"); } launch_row("blues " + n, "goo", n, "joy", "round"); } }
    for r in l.reds {
        let x = launch_lane(r.c); let hop = abs(sin(time * 8.0 + r.at + r.c)) * 0.12;
        if r.n >= 100 { this.draw_captain(x, r.at, 1.0); } else if r.n > 0 { solid_model(if r.quick { "quicks " + min(r.n, 8) } else { "reds " + launch_shown(r.n) }, #{ x: x, y: if r.quick { hop * 5.0 } else { hop }, z: -r.at }); }
        if r.foe > 0 { solid_model("blues " + launch_shown(r.foe), #{ x: x, y: abs(sin(time * 9.0 + r.c)) * 0.12, z: -r.at + 0.8, turn: 180.0 }); }
    }
    for b in l.blues {
        let hop = if b.at < 3.4 { sin((b.at - 1.9) / 1.5 * 180.0 * 0.01745) * 1.0 } else { abs(sin(time * 10.0 + b.at * 2.0)) * 0.12 };
        solid_model("blues " + launch_shown(b.n), #{ x: b.x, y: hop, z: -b.at, turn: 180.0 });
    }
    if l.berries.len() > 0 { if model("ladle berry") { solid_ball(#{ x: 0, y: 0, z: 0, size: 0.24, color: "berry", look: "glow" }); end_model(); } for b in l.berries { solid_model("ladle berry", #{ x: b.x, y: 0.5, z: -b.at }); } }
    draw_puffs(l.puffs);
    // The signs, which come up out of the road, and sink into it at the end
    let up = min(l.up, limit(l.left * 2.0, 0.0, 1.0)); let sink = (1.0 - up) * -2.2;
    for g in l.gates {
        let roped = g.need > 0; let color = if g.times == 0 { "bad" } else if g.most > 1 { "gold" } else { "good" }; let name = "launch gate " + color; let hit = g.glow > l.t;
        if model(name) {
            for i in [-1, 1] { solid_can(#{ x: i * 0.97, y: 0.9, z: 0, w: 0.15, h: 1.8, color: color }); solid_ball(#{ x: i * 0.97, y: 1.85, z: 0, size: 0.25, color: "star" }); }
            solid_block(#{ x: 0, y: 1.42, z: 0, w: 1.95, h: 0.72, d: 0.1, round: 0.06, color: color }); solid_block(#{ x: 0, y: 0.52, z: 0, w: 1.8, h: 1.0, d: 0.04, round: 0.02, color: fade(color, 0.28), look: "jelly" });
            if color == "bad" { for k in 0..6 { solid_can(#{ x: k * 0.3 - 0.75, y: 0.18, z: 0.1, w: 0.22, h: 0.36, top: 0, color: "steel" }); } }
            end_model();
        }
        solid_model(name, #{ x: g.x, y: sink, z: -gate, size: if hit { 1.03 } else { 1.0 } });
        if !roped { continue; }
        // The rope bends and turns red as more push at it
        let part = g.push * 1.0 / g.need; let bend = part * 0.75 + if hit { 0.05 } else { 0.0 }; let rope = mix("#e8c27a", "#ff2a1f", part);
        for k in 0..9 { let e = (k - 4) / 4.0; let out = (1.0 - e * e) * bend; let lean = -e * bend * 2.0; for y in [0.36, 0.66] { solid_block(#{ x: g.x + e * 0.92, y: y + sink, z: -gate - 0.12 - out, w: 0.26 + abs(lean) * 0.06, h: 0.11, d: 0.11, round: 0.05, turn: lean * 34.0, color: rope }); } }
        if g.push > 0 { let n = launch_shown(g.push); solid_model("blues " + n, #{ x: g.x, y: abs(sin(time * 12.0)) * 0.08, z: -gate + 0.55 - bend, size: 1.12, turn: 180.0 }); }
    }
    if l.slide > 0 {
        if model("launch slide") { for i in [-1, 1] { solid_can(#{ x: i * 0.85, y: 0.8, z: 0, w: 0.14, h: 1.6, color: "double" }); } solid_block(#{ x: 0, y: 1.35, z: 0, w: 1.75, h: 0.66, d: 0.1, round: 0.06, color: "double" }); solid_block(#{ x: 0, y: 0.5, z: 0, w: 1.6, h: 1.0, d: 0.04, round: 0.02, color: fade("double", 0.3), look: "jelly" }); end_model(); }
        solid_block(#{ x: 0, y: 0.03, z: -launch_slide(), w: 6.2, h: 0.05, d: 0.16, color: "steel" });
        solid_model("launch slide", #{ x: launch_slide_x(l.t), y: 0, z: -launch_slide() });
    }
    // The ladle on its cart
    if model("ladle cart") {
        solid_block(#{ x: 0, y: 0.3, z: 0, w: 0.95, h: 0.2, d: 1.1, round: 0.05, color: "trunk", look: "wood" });
        for i in [-1, 1] { for k in [-1, 1] { solid_can(#{ x: i * 0.54, y: 0.24, z: k * 0.36, w: 0.46, h: 0.13, roll: 90, color: "star" }); } solid_block(#{ x: i * 0.3, y: 0.66, z: -0.1, w: 0.12, h: 0.7, d: 0.24, round: 0.04, color: "trunk", look: "wood" }); }
        solid_can(#{ x: 0, y: 0.95, z: -0.1, w: 0.16, h: 0.8, roll: 90, color: "steel" }); end_model();
    }
    if model("ladle") {
        solid_can(#{ x: 0, y: 0, z: 0.5, w: 0.13, h: 1.3, tilt: 90, color: "steel" }); solid_ball(#{ x: 0, y: 0.0, z: 1.3, w: 0.72, h: 0.44, d: 0.72, color: "steel" }); solid_can(#{ x: 0, y: 0.2, z: 1.3, w: 0.78, h: 0.08, color: "light" });
        solid_goo(#{ x: 0, y: 0.18, z: 1.3, w: 0.44, h: 0.46, turn: 180, color: "goo", mood: "joy" }); end_model();
    }
    let x = limit(this.x, -2.7, 2.7); solid_model("ladle cart", #{ x: x, y: 0, z: -1.75 }); solid_model("ladle", #{ x: x, y: 0.95, z: -1.85, tilt: -l.kick * 70.0 });
}
fn draw_launch_words() {
    let l = this.launch; let gate = launch_gate();
    for r in l.reds { if r.at > 24.0 { continue; } let x = launch_lane(r.c); if r.n > 4 { words_at("" + r.n, x, if r.n >= 100 { 1.9 } else { 0.95 }, r.at, 0.62, 0.075, "#ffd9d4"); } if r.foe > 4 { words_at("" + r.foe, x, 0.75, r.at - 0.9, 0.62, 0.075, "#bfe0ff"); } }
    if l.slide > 0 { words_at("x" + l.slide, launch_slide_x(l.t), 1.35, launch_slide() - 0.1, 0.85, 0.12, "light"); }
    if l.up < 1.0 || l.left < 0.4 { return; }
    for g in l.gates {
        words_at(if g.times == 0 { "Pop" } else { "x" + g.times }, g.x, 1.42, gate - 0.1, 0.85, 0.13, if l.left < 2.5 && (l.left * 5.0).to_int() % 2 == 0 { "star" } else { "light" });
        if g.need > 0 { words_at("" + (g.need - g.push), g.x, 0.5, gate - 0.2, 0.8, 0.12, "star"); }
    }
}

/* ---- Stands have been added between the others, so a game from before then finds its own again under other numbers ---- */

// The stands of a land, for each number of them there has been: those from the start by their number, and the new ones by a letter
fn stand_order(each) { switch each { 6 => "123456", _ => "123L45C6" } }
fn stand_now(n, each) {
    let old = stand_order(each); let new_order = stand_order(journey().each); let lands = journey().pages.len();
    if n > old.len() * lands { return n + (new_order.len() - old.len()) * lands; }
    (n - 1) / old.len() * new_order.len() + new_order.index_of(old[(n - 1) % old.len()]) + 1
}
fn renumber() {
    let was = this.per ?? 6; this.per = journey().each; if was == this.per { return; }
    let trek = this.trek; let stars = [];
    for i in 0..trek.stars.len() { let n = stand_now(i + 1, was); while stars.len() < n { stars.push(0); } stars[n - 1] = trek.stars[i]; }
    trek.stars = stars; if trek.level > 0 { trek.level = stand_now(trek.level, was); } trek.reached = stand_now(trek.reached, was); this.trek = trek;
    if this.lost_at != () && this.lost_at > 0 { this.lost_at = stand_now(this.lost_at, was); }
    let told = []; for part in this.told ?? [] { told.push(if part == "end" || part == "red sign" { part } else { part[0].to_string() + stand_now(parse_int(part.sub_string(1)), was) }); } this.told = told;
}

/* ---- Charge stands: the squad runs up the bridge by itself, and you steer it: through one of two signs, round what's in the way, and
   into the last crowd, one for one. `charge` is #{ d, way, all, puffs, ... }, where `d` is how far they've run, and `way` has what's
   still to come, nearest first, each with `at`, how far from the start it is:
     "pair": #{ left, right, slide }, two signs, each #{ op, n, need }: "+" and "-" and "x", and a rope across one with a `need`, which has to be pushed away first
     "rocks": #{ xs, slide }, which pop whoever runs into them
     "reds": #{ side, n }, a crowd on one half of the bridge, and "last": #{ n }, the one at the end ---- */

fn charge_speed() { 4.7 }
// In words: "+6/-3" are two signs, "r30:3/+8" a rope before x3, "~" before a pair makes it slide. "o-1.4,1" are rocks there, "m" one that
// rolls from side to side, "l6" and "g10" a crowd on the left and the right, and "K90" the last one
fn charge_from(plan) {
    let way = []; let at = 11.0; let hard = (plan.pace ?? 1.0) * this.harder;
    for word in plan.charge.split(" ") {
        let first = word[0].to_string(); let rest = word.sub_string(1);
        way.push(switch first {
            "o" => #{ kind: "rocks", at: at, xs: rest.split(",").map(|x| parse_float(x)), slide: false },
            "m" => #{ kind: "rocks", at: at, xs: [0.0], slide: true },
            "l" | "g" => #{ kind: "reds", at: at, side: if first == "l" { 0 } else { 1 }, n: parse_int(rest) },
            "K" => #{ kind: "last", at: at + 6.0, n: max((parse_int(rest) * hard).round().to_int(), 1), most: 1, acc: 0.0 },
            _ => { let two = (if first == "~" { rest } else { word }).split("/"); #{ kind: "pair", at: at, left: charge_sign(two[0]), right: charge_sign(two[1]), slide: first == "~" } }
        });
        at += if first == "o" || first == "m" { 7.0 } else { 9.0 };
    }
    let last = way.len() - 1; way[last].most = way[last].n;
    #{ d: 0.0, way: way, all: way[last].at, last: way[last].n, held: false, push: 0.0, leap: 0.0, puffs: [], t: 0.0 }
}
fn charge_sign(word) {
    let first = word[0].to_string();
    if first == "r" { let parts = word.sub_string(1).split(":"); return #{ op: "x", n: parse_int(parts[1]), need: parse_int(parts[0]), most: parse_int(parts[0]) }; }
    #{ op: first, n: parse_int(word.sub_string(1)), need: 0, most: 0 }
}
// Where the post between two signs is, and where a rolling rock is
fn charge_post(one, t) { if one.slide { sin(t * 1.3 + one.at) * 1.1 } else { 0.0 } }
fn charge_rock(one, x, t) { if one.slide { sin(t * 1.5 + one.at) * 2.1 } else { x } }

fn step_charge(seconds) {
    let c = this.charge; c.t += seconds; let was = c.d; let ahead = c.way[0]; let gap = ahead.at - c.d;
    // At a rope the squad stops and pushes, each goo for one of its number in a second, while the crowd behind it leaps at them
    if ahead.kind == "pair" && gap <= 0.9 {
        let side = if c.held { c.side } else if this.x < charge_post(ahead, c.t) { "left" } else { "right" }; let sign = ahead[side];
        if sign.need > 0 {
            c.held = true; c.side = side; c.push += seconds * this.goos; let k = min(c.push.to_int(), sign.need); c.push -= k; sign.need -= k; if k > 0 { this.ring("thud"); }
            c.leap -= seconds; if c.leap <= 0.0 && sign.need > 0 { c.leap = 0.3; this.leaps.push(#{ x: if side == "left" { -1.5 } else { 1.5 } + (luck(c.t * 71.0) - 0.5) * 2.0, at: 2.4, t: 0.0 }); }
            ahead[side] = sign; c.way[0] = ahead; this.charge = c;
            if sign.need > 0 { return; }
            sound("boom"); shake(0.3); this.say_at("Snap!", this.x, 1.8, 1.0, 0.1, "gold");
        }
        if gap <= 0.3 || c.held { c.way.remove(0); c.held = false; c.push = 0.0; this.charge = c; this.charge_takes(sign); return; }
    } else if ahead.kind == "last" && gap <= 1.5 + this.squad_wide() * 0.6 {
        // One for one, until one side is gone
        ahead.acc += seconds * max(14.0, min(ahead.n, this.goos) * 1.7); let k = min(ahead.acc.to_int(), min(ahead.n, this.goos));
        if k > 0 { ahead.acc -= k; ahead.n -= k; for i in 0..2 { if c.puffs.len() < 20 { c.puffs.push(#{ x: this.x * 0.5 + (luck(c.t * 97.0 + i * 5) - 0.5) * 4.0, at: gap - 0.6, t: 0.0 }); } } this.fling((luck(c.t * 31.0) - 0.5) * 4.0, gap, "goo"); }
        c.way[0] = ahead; let i = 0; while i < c.puffs.len() { c.puffs[i].t += seconds * 2.2; if c.puffs[i].t >= 1.0 { c.puffs.remove(i); } else { i += 1; } }
        this.charge = c; if k > 0 { this.lose(k); }
        if this.phase == "run" && ahead.n <= 0 { this.win(); }
        return;
    } else if ahead.kind == "rocks" && gap <= 0.0 {
        // Only those who run right into one are lost
        let shown = min(this.goos, most_shown()); let close = squad_close(shown); let gone = 0;
        for i in 0..shown { let x = limit(this.x + squad_place(i, close)[0], -3.05, 3.05); for r in ahead.xs { if abs(charge_rock(ahead, r, c.t) - x) < 0.72 { gone += this.stands_for(i); break; } } }
        c.way.remove(0); this.charge = c; if gone > 0 { this.lose(gone); shake(0.25); this.ring("thud"); } return;
    } else if ahead.kind == "reds" && gap <= 0.6 {
        c.way.remove(0); this.charge = c;
        if (this.x < 0.0) == (ahead.side == 0) { let n = min(ahead.n, this.goos); for i in 0..min(n, 6) { this.fling(this.x + (i - 3) * 0.3, 0.8, "goo"); } this.lose(n); shake(0.25); }
        return;
    }
    c.d += seconds * charge_speed(); this.charge = c;
}
// What a sign does to the squad, up to 900 goos
fn charge_takes(sign) {
    switch sign.op {
        "x" => this.join(limit(this.goos * (sign.n - 1), 0, max(900 - this.goos, 0)), this.x),
        "+" => this.join(sign.n, this.x),
        _ => this.lose(sign.n)
    }
}
// Three stars when half as many as the last crowd are left over, and two for a fifth. Before that, as if they met now
fn charge_stars() { let last = max(this.charge.last, 1); let ahead = this.charge.way[0]; let left = this.goos - if ahead.kind == "last" { ahead.n } else { last }; if left * 2 >= last { 3 } else if left * 5 >= last { 2 } else { 1 } }
fn charge_back() { let c = this.charge; c.held = false; for i in 0..c.way.len() { c.way[i].at += 6.0; } this.charge = c; }

// Which way is best: the sign that leaves most goos, round the rocks and the crowds before it
fn best_charge() {
    let c = this.charge; let want = (); let far = 0.0;
    for one in c.way {
        let gap = one.at - c.d; if gap > 13.0 { break; } let t = c.t + max(gap, 0.0) / charge_speed(); let wide = this.squad_wide();
        if one.kind == "pair" {
            let worth = []; for sign in [one.left, one.right] { let takes = sign.need * 1.0 / max(this.goos, 1); let left = this.goos - takes / 0.3; worth.push(switch sign.op { "x" => left * sign.n, "+" => left + sign.n, _ => left - sign.n }); }
            want = charge_post(one, t) + if worth[0] > worth[1] { -1.4 } else { 1.4 }; break;
        }
        if one.kind == "reds" { want = if one.side == 0 { 1.4 } else { -1.4 }; break; }
        if one.kind == "rocks" {
            let best = -99.0; for k in 0..11 { let x = k * 0.52 - 2.6; let room = 9.0; for r in one.xs { room = min(room, abs(charge_rock(one, r, t) - x)); } room = min(room, wide + 0.72) - abs(x - this.x) * 0.05; if room > best { best = room; want = x; } } break;
        }
        want = 0.0; break;
    }
    limit(if want == () { this.x } else { want }, -reach(), reach())
}

/* Drawing it */

fn draw_charge() {
    let c = this.charge; let b = this.bridge; let time = this.time; let run = c.d;
    // The road of planks, which goes by under them, with the posts beside it
    let road = paint("road" + b); let dark = mix(road, "#3a2418", 0.22);
    if model("charge road" + b) { for k in 0..46 { solid_block(#{ x: 0, y: -0.12, z: 5.0 - k * 0.9, w: 6.7, h: 0.24, d: 0.84, round: 0.04, color: if k % 2 == 0 { road } else { dark }, look: "wood", seed: k % 2 }); } end_model(); }
    solid_model("charge road" + b, #{ x: 0, y: 0, z: run % 1.8 });
    if model("charge side" + b) { for s in [-1, 1] { solid_block(#{ x: s * 3.4, y: 0.55, z: -16.5, w: 0.16, h: 0.16, d: 44.0, color: "edge" + b }); for k in 0..14 { solid_can(#{ x: s * 3.4, y: 0.4, z: 5.0 - k * 3.0, w: 0.34, h: 1.0, color: "edge" + b, look: "stone" }); } } end_model(); }
    solid_model("charge side" + b, #{ x: 0, y: 0, z: run % 3.0 });
    let i = c.way.len() - 1;
    while i >= 0 {
        let one = c.way[i]; i -= 1; let at = one.at - run; if at > 38.0 { continue; }
        if one.kind == "pair" {
            let post = charge_post(one, c.t);
            for s in 0..2 {
                let sign = if s == 0 { one.left } else { one.right }; let color = if sign.op == "-" { "bad" } else if sign.op == "x" { "gold" } else { "good" }; let name = "charge sign " + color;
                if model(name) {
                    for e in [-1, 1] { solid_can(#{ x: e * 1.42, y: 0.95, z: 0, w: 0.17, h: 1.9, color: color }); solid_ball(#{ x: e * 1.42, y: 1.95, z: 0, size: 0.28, color: "star" }); }
                    solid_block(#{ x: 0, y: 1.45, z: 0, w: 2.8, h: 0.8, d: 0.1, round: 0.06, color: color }); solid_block(#{ x: 0, y: 0.52, z: 0, w: 2.7, h: 1.05, d: 0.04, round: 0.02, color: fade(color, 0.3), look: "jelly" }); end_model();
                }
                let x = post + s * 3.0 - 1.5; solid_model(name, #{ x: x, y: 0, z: -at });
                if sign.need > 0 {
                    let part = 1.0 - sign.need * 1.0 / sign.most; let rope = mix("#e8c27a", "#ff2a1f", part);
                    for k in 0..9 { let e = (k - 4) / 4.0; let out = (1.0 - e * e) * part * 0.6; for y in [0.36, 0.66] { solid_block(#{ x: x + e * 1.32, y: y, z: -at + 0.12 - out, w: 0.38, h: 0.12, d: 0.12, round: 0.05, turn: -e * part * 45.0, color: rope }); } }
                }
            }
        } else if one.kind == "rocks" {
            for x in one.xs { let x = charge_rock(one, x, c.t); solid_ball(#{ x: x, y: 0.6, z: -at, size: 1.3, roll: if one.slide { -x * 95.0 } else { 0 }, color: "rock", look: "rock", seed: 5 }); solid_can(#{ x: x, y: 0.02, z: -at, w: 1.5, h: 0.03, color: fade("bad", 0.45) }); }
        } else if one.kind == "reds" {
            let x = one.side * 3.0 - 1.5; let many = min((one.n + 11) / 12, 4); for k in 0..many { let n = min(one.n - k * 12, 12); let name = "reds " + n; launch_row(name, "foe", n, "angry", "round"); solid_model(name, #{ x: x + if many == 1 { 0.0 } else { (k % 2) * 1.24 - 0.62 }, y: abs(sin(time * 8.0 + k)) * 0.12, z: -at - (k / 2) * 1.2 }); }
        } else if one.n > 0 {
            let many = min((one.n + 11) / 12, 20); for k in 0..many { let n = min(one.n - k * 12, 12); let name = "reds " + n; launch_row(name, "foe", n, "angry", "round"); solid_model(name, #{ x: launch_lane([2, 1, 3, 0, 4][k % 5]), y: abs(sin(time * 8.0 + k * 1.7)) * 0.12, z: -at - (k / 5) * 1.25 }); }
        }
    }
    if this.leaps.len() > 0 { make_flung(); for l in this.leaps { let t = l.t; solid_model("jumps", #{ x: l.x + (this.x - l.x) * 0.6 * t, y: sin(t * 180.0 * 0.01745) * 0.9 + 0.25 * t, z: -l.at + (l.at + 0.1) * t * 0.7 }); } }
    draw_puffs(c.puffs);
}
// The isles go by as they run
fn draw_charge_land() {
    let b = this.bridge; let run = this.charge.d;
    solid_block(#{ x: 0, y: -4.4, z: -26.0, w: 130, h: 0.4, d: 110, color: "sea" + b, look: "water", flow: this.time * 0.16 });
    for n in 0..12 {
        let s = (n % 2) * 2 - 1; let k = n + b * 40; let size = 4.0 + luck(k + 20) * 2.4; let name = "charge isle " + b + " " + n % 6; let z = 9.0 - (n * 4.6 + 60.0 - run % 55.2) % 55.2;
        if model(name) {
            let k = n % 6 + b * 40; solid_can(#{ x: 0, y: -3.9, z: 0, w: size * 1.05, h: 2.0, top: 0.92, color: "rock", look: "rock" }); solid_can(#{ x: 0, y: -2.75, z: 0, w: size * 1.1, h: 0.5, round: 0.22, color: "grass" + b, look: if b == 2 { "plain" } else { "grass" } });
            if b == 1 && k % 3 != 0 { grow_cactus(0.0, -2.5, 0.0, 1.3, 2.2 + luck(k) * 1.2, "leaves1", k); } else if b == 3 && k % 2 == 0 { grow_glowcap(0.0, -2.5, 0.0, 2.0, 2.6 + luck(k), 0.2, "#8d7fd0", "glow3", "glow"); } else { solid_tree(#{ x: 0, y: -2.5, z: 0, w: 2.6, h: 3.4 + luck(k + 9), color: "leaves" + b, trunk: "trunk", seed: k, kind: if b == 2 { "pine" } else { "leafy" } }); }
            end_model();
        }
        solid_model(name, #{ x: s * (7.8 + luck(k) * 4.0), y: 0, z: z });
    }
}
fn draw_charge_words() {
    let c = this.charge; let i = c.way.len() - 1;
    while i >= 0 {
        let one = c.way[i]; i -= 1; let at = one.at - c.d; if at > 32.0 { continue; }
        if one.kind == "pair" { let post = charge_post(one, c.t); for s in 0..2 { let sign = if s == 0 { one.left } else { one.right }; let x = post + s * 3.0 - 1.5; words_at(sign.op + sign.n, x, 1.45, at - 0.1, 0.95, 0.15, "light"); if sign.need > 0 { words_at("" + sign.need, x, 0.52, at - 0.3, 0.8, 0.13, "star"); } } }
        else if one.kind == "reds" { words_at("" + one.n, one.side * 3.0 - 1.5, 1.05, at, 0.9, 0.12, "#ffd9d4"); }
        else if one.kind == "last" && one.n > 0 { words_at("" + one.n, 0.0, 1.5, at, 1.5, 0.15, "#ffd9d4"); }
    }
}
/* ---- Drawing ---- */

fn bridge_now() { content("bridges")[this.bridge] }
fn look() { camera(this.x * 0.24, 8.3, 6.9, this.x * 0.24, 0.0, -6.6, 43); }

// Up to four goos of the crowd, made once. `on` says who of them is there
fn part_of_row(kind, on, far) { part_of_row(kind, on, far, 0); }
// (The `n`th of rows that are one piece stands behind the others, and hops a little apart from them)
fn part_of_row(kind, on, far, n) {
    for k in 0..4 {
        if (on / [1, 2, 4, 8][k]) % 2 == 0 { continue; }
        let x = (k - 1.5) * 0.37; let back = n * gap(); let hop = luck(k * 3 + 7) * 0.05 + (n % 2) * 0.05; let turn = (luck(k + 11) - 0.5) * 16.0;
        solid_goo(#{ x: x, y: hop, z: (luck(k + 31) - 0.5) * 0.16 - back, w: 0.45, h: 0.5, turn: turn, color: if kind == "q" { "quick" } else { "foe" }, eyes: if kind == "q" { "slits" } else { "round" }, mood: "angry", wears: if far { [] } else { switch kind { "a" => ["helmet"], "q" => ["horns"], "b" => ["beanie"], "t" => ["top_hat"], _ => [] } } });
        // (Far away a hat is one piece in place of three)
        if far { switch kind {
            "b" => solid_ball(#{ x: x, y: hop + 0.46, z: -back, w: 0.31, h: 0.27, d: 0.31, color: "#35a7e0" }),
            "a" => solid_ball(#{ x: x, y: hop + 0.44, z: -back, w: 0.4, h: 0.3, d: 0.4, color: "star" }),
            "t" => solid_can(#{ x: x, y: hop + 0.55, z: -back, w: 0.24, h: 0.24, color: "#3b3550" }),
            _ => ()
        } }
    }
}
// A pack's parts: those with a hat apart from those who lost it, and where its shields are
fn look_of_pack(kind, cells) {
    let hats = kind == "b" || kind == "a" || kind == "t"; let first = if kind == "s" { "r" } else { kind }; let parts = []; let shields = []; let on = 0; let bare = 0;
    for k in 0..4 { let has = cells[k]; if has > 0 { if hats && has == 1 { bare += 1 << k; } else { on += 1 << k; } if kind == "s" && has > 1 { shields.push((k - 1.5) * 0.37); } } }
    // (Those without a hat look the same near and far)
    if on > 0 { parts.push(#{ name: "pack " + first + on, far: if hats { "far " + first + on } else { "pack " + first + on }, kind: first, on: on }); }
    if bare > 0 { parts.push(#{ name: "pack r" + bare, far: "pack r" + bare, kind: "r", on: bare }); }
    #{ parts: parts, shields: shields }
}

fn draw_packs() {
    for r in 0..this.packs.len() {
        let kind = this.packs[r].kind; let at = this.packs[r].at; let x = this.packs[r].x;
        if kind == "k" { continue; }
        if kind == "K" { this.draw_king(x, at, this.packs[r].hp * 1.0 / this.packs[r].most); continue; }
        if kind == "C" { this.draw_captain(x, at, this.packs[r].hp * 1.0 / this.packs[r].most); continue; }
        if is_thing(kind) { this.draw_thing(kind, x, at); continue; }
        // (What a pack looks like is worked out when it changes, and not each time it's drawn)
        if this.packs[r].look == () { this.packs[r].look = look_of_pack(kind, this.packs[r].cells); }
        let look = this.packs[r].look; let up = abs(sin(this.time * if kind == "q" { 13.0 } else { 8.0 } + at * 2.1 + this.packs[r].side * 1.1)) * (0.12 + this.bold * this.bold * 0.16) * (if this.packs[r].dash == true { 2.6 } else { 1.0 });
        // (Tilting them too would take as long as all the rest, and nobody sees it)
        let far = at > 13.0;
        for p in look.parts { let name = if far { p.far } else { p.name }; if model(name) { part_of_row(p.kind, p.on, far); end_model(); } solid_model(name, #{ x: x, y: up, z: -at, turn: if at < 0.0 && this.packs[r].back == true { 180.0 } else { 0.0 } }); }
        if look.shields.len() > 0 { make_flung(); for s in look.shields { solid_model("flung shield", #{ x: x + s, y: 0.34 + up, z: -at + 0.3 }); } }
    }
    // The far ones, who walk as one
    let high = 0.12 + this.bold * this.bold * 0.16; let time = this.time * 8.0;
    for s in 0..2 {
        if this.far[s].len() == 0 { continue; }
        if this.trains[s] == () { this.trains[s] = trains_of(this.far[s]); }
        let drift = this.drift[s];
        for one in this.trains[s] {
            let kind = one.kind; let at = one.at - drift; let x = one.x;
            if kind == "k" { continue; } if kind == "K" { this.draw_king(x, at, 1.0); continue; } if kind == "C" { this.draw_captain(x, at, 1.0); continue; } if is_thing(kind) { this.draw_thing(kind, x, at); continue; }
            let up = abs(sin(time * (if kind == "q" { 1.625 } else { 1.0 }) + at * 2.1 + s * 1.1)) * high; let many = one.many;
            for p in one.look.parts {
                let name = "train" + many + p.far;
                if model(name) { for k in 0..many { part_of_row(p.kind, p.on, true, k); } end_model(); }
                solid_model(name, #{ x: x, y: up, z: -at });
            }
            if one.look.shields.len() > 0 { make_flung(); for k in 0..many { for d in one.look.shields { solid_model("flung shield", #{ x: x + d, y: 0.34 + up, z: -at - k * 0.52 + 0.3 }); } } }
        }
    }
    // Those who jump at your goos
    if this.leaps.len() > 0 { make_flung(); }
    for l in this.leaps { let t = l.t; solid_model("jumps", #{ x: l.x + (this.x - l.x) * 0.6 * t, y: sin(t * 180.0 * 0.01745) * 0.9 + 0.25 * t, z: -l.at + (l.at + 0.1) * t * 0.7 }); }
}

// At the end of the story the crowd sits down on the bridge
fn draw_friends() {
    for r in 0..9 {
        let name = "friends" + r % 3;
        if model(name) {
            for i in 0..7 { let k = i + r % 3 * 7; solid_goo(#{ x: (i - 3) * 0.42, y: 0.0, z: (luck(k + 3) - 0.5) * 0.3, w: 0.5, h: 0.4, turn: (luck(k + 11) - 0.5) * 50.0, color: "foe", eyes: "round", mood: if k % 3 == 0 { "joy" } else { "happy" }, wears: switch k { 4 => ["scarf"], 8 | 19 => ["beanie"], 13 => ["helmet"], 16 => ["top_hat"], _ => [] } }); }
            end_model();
        }
        solid_model(name, #{ x: (luck(r + 60) - 0.5) * 0.3, y: 0.0, z: -3.2 - r * 0.95, turn: (luck(r + 70) - 0.5) * 8.0 });
    }
}

fn draw_captain(x, at, part) {
    let step = this.time * 5.0 + x * 3.0; let hit = this.hurt > 0.06 && at < 14.0;
    solid_goo(#{ name: "captain" + if x < 0.0 { 0 } else { 1 }, x: x + sin(step) * 0.05, y: abs(sin(step)) * 0.14, z: -at, w: 1.45, h: 1.5, turn: sin(step) * 5.0, color: if hit { "#ffb0a8" } else { "captain" }, eyes: "slits", mood: if part < 0.35 { "worried" } else { "angry" }, wears: ["horns"] });
}

fn draw_king(x, at, part) {
    let look = this.bridge_now(); let lean = x; let up = 0.0;
    if this.blow != () { lean += (this.blow.lanes[0] - 1) * 0.4; up = max(0.5 - abs(this.blow.left - 0.45), 0.0) * 2.2; }
    let size = 2.2 + part * 0.5;
    solid_goo(#{ name: "king", x: lean, y: up, z: -at, w: size, h: size * 0.94, color: if this.hurt > 0.06 { mix(look.king, "#ffffff", 0.45) } else { look.king }, eyes: look.eyes, wears: look.wears, mood: if this.dizzy > 0.0 { "dizzy" } else { "angry" } });
}

fn draw_blow() {
    if this.blow == () { return; }
    let near = 1.0 - this.blow.left / 1.6; let color = this.bridge_now().king;
    for l in this.blow.lanes {
        let x = (l - 1) * lane_x(); let w = if l == 1 { 2.7 } else { 1.4 };
        solid_can(#{ x: x, y: 0.03, z: 0.2, w: w, h: 0.05, d: 2.4, color: "bad", look: "glow" });
        solid_can(#{ x: x, y: 0.05, z: 0.2, w: w * (0.9 - near * 0.8), h: 0.05, d: 2.2 * (0.9 - near * 0.8), color: "road" + this.bridge });
        solid_ball(#{ x: x, y: 0.6 + this.blow.left * 4.0, z: 0.2, size: 0.8, color: color, look: "rock", seed: l });
    }
}

// The bridge as pieces that never change, each made once: its road with lanes and walls, a pier under it, and what's beside it
fn draw_bridge() {
    let b = this.bridge; let road = "road" + b; let edge = "edge" + b; let lane = "lane" + b; let line = line();
    let wide = this.launch != (); let bridge = "bridge " + b + wide;
    if model(bridge) {
        solid_block(#{ x: 0, y: -0.3, z: -17.0, w: 6.9, h: 0.6, d: 50.0, color: road, look: "stone" });
        for s in [-1, 1] {
            // The side lanes, a little raised, with a wall along the crowd's, and the bridge's own walls outside
            if !wide { solid_block(#{ x: s * 2.42, y: 0.02, z: -line - 17.6, w: 1.45, h: 0.08, d: 35.0, color: lane });
            solid_block(#{ x: s * 1.6, y: 0.16, z: -line - 17.6, w: 0.2, h: 0.36, d: 35.0, color: edge, look: "stone" }); }
            solid_block(#{ x: s * 3.36, y: 0.2, z: -17.0, w: 0.34, h: 0.6, d: 50.0, color: edge, look: "stone" });
            for k in 0..13 { solid_block(#{ x: s * 3.36, y: 0.62, z: 6.0 - k * 3.6, w: 0.42, h: 0.42, d: 0.9, color: edge, look: "stone" }); }
            if !wide { solid_can(#{ x: s * 1.6, y: 0.65, z: -line, w: 0.36, h: 1.4, color: edge, look: "stone" }); }
            // (And one wall behind you, where nobody gets past)
            for k in 0..5 { solid_block(#{ x: s * (0.33 + k * 0.62), y: 0.28 + (k % 2) * 0.05, z: 2.45, w: 0.6, h: 0.6 + (k % 2) * 0.12, d: 0.4, round: 0.06, color: "wall", look: "stone", seed: k }); }
            if !wide { solid_can(#{ x: s * 1.6, y: 1.55, z: -line, w: 0.42, h: 0.5, top: 0, color: "steel" }); }
        }
        for k in 0..4 { solid_block(#{ x: 0, y: -3.2, z: -2.0 - k * 11.0, w: 5.6, h: 5.4, d: 2.2, color: edge, look: "stone" }); }
        end_model();
    }
    solid_model(bridge, #{ x: 0, y: 0, z: 0 });
    // The far end, where they come from
    if model("far gate " + b) {
        for s in [-1, 1] {
            solid_can(#{ x: s * 2.5, y: 2.0, z: 0, w: 2.0, h: 5.4, color: edge, look: "stone" });
            solid_can(#{ x: s * 2.5, y: 5.5, z: 0, w: 2.5, h: 1.9, top: 0, color: this.bridge_now().king });
        }
        solid_block(#{ x: 0, y: 4.0, z: 0, w: 4.4, h: 1.2, d: 0.9, color: edge, look: "stone" });
        solid_block(#{ x: 0, y: 1.6, z: -0.6, w: 4.0, h: 3.8, d: 0.2, color: "#1a1030" });
        end_model();
    }
    solid_model("far gate " + b, #{ x: 0, y: 0, z: -37.5 });
}

fn draw_land() {
    let b = this.bridge;
    solid_block(#{ x: 0, y: -4.4, z: -26.0, w: 130, h: 0.4, d: 110, color: "sea" + b, look: "water", flow: this.time * 0.16 });
    if model("isles " + b) {
        for n in 0..7 { for s in [-1, 1] {
            let k = n * 2 + (s + 1) / 2 + b * 40; let x = s * (7.6 + luck(k) * 4.0 + n * 0.5); let z = 3.0 - n * 7.0 - luck(k + 50) * 3.0; let size = 4.0 + luck(k + 20) * 2.4;
            solid_can(#{ x: x, y: -3.9, z: z, w: size * 1.05, h: 2.0, top: 0.92, color: "rock", look: "rock" });
            solid_can(#{ x: x, y: -2.75, z: z, w: size * 1.1, h: 0.5, round: 0.22, color: "grass" + b, look: if b == 2 { "plain" } else { "grass" } });
        } }
        end_model();
    }
    solid_model("isles " + b, #{ x: 0, y: 0, z: 0 });
    // What grows there, in three groups that sway each in its own time
    for g in 0..3 {
        if model("trees" + g + " " + b) {
            for n in 0..7 { for s in [-1, 1] {
                let k = n * 2 + (s + 1) / 2 + b * 40; let x = s * (7.6 + luck(k) * 4.0 + n * 0.5); let z = 3.0 - n * 7.0 - luck(k + 50) * 3.0; if k % 3 != g { continue; }
                if b == 1 && k % 3 != 0 { grow_cactus(x, 0.0, z, 1.3, 2.2 + luck(k) * 1.2, "leaves1", k); }
                else if b == 3 && k % 2 == 0 { grow_glowcap(x, 0.0, z, 2.0, 2.6 + luck(k), 0.2, "#8d7fd0", "glow3", "glow"); }
                else { solid_tree(#{ x: x, y: 0.0, z: z, w: 2.6, h: 3.4 + luck(k + 9), color: "leaves" + b, trunk: "trunk", seed: k, kind: if b == 2 { "pine" } else { "leafy" } }); }
            } }
            end_model();
        }
        solid_model("trees" + g + " " + b, #{ x: 0, y: -2.5, z: 0, sway: sin(this.time * (1.0 + g * 0.23) + g * 2.0) * if b == 1 { 0.008 } else { 0.025 } });
    }
}

// A sign: a panel on two feet, with what it brings
fn draw_signs(s) {
    for i in 0..this.sides[s].boards.len() {
        let color = sign_color(this.sides[s].boards[i].what, this.sign_now(this.sides[s].boards[i]), s);
        if model("sign " + color) {
            solid_block(#{ x: 0, y: 0.72, z: 0, w: 1.16, h: 0.86, d: 0.07, round: 0.03, color: fade(color, 0.72), look: "jelly" });
            solid_block(#{ x: 0, y: 1.17, z: 0, w: 1.22, h: 0.07, d: 0.1, round: 0.03, color: color, look: "glow" });
            for e in [-1, 1] { solid_can(#{ x: e * 0.6, y: 0.6, z: 0, w: 0.11, h: 1.2, color: color }); }
            // Who joins you looks over the top. A red sign is cracked, and whoever is on it isn't happy
            if color == "bad" {
                solid_goo(#{ x: -0.3, y: 1.12, z: -0.02, w: 0.42, h: 0.36, color: "#c9d3ea", mood: "sad", turn: 10 });
                for c in [[-0.2, 1.0, 35], [-0.08, 0.86, -30], [0.02, 0.7, 40], [0.2, 0.5, -35], [0.32, 0.38, 30]] { solid_block(#{ x: c[0] + 0.22, y: c[1], z: 0.045, w: 0.045, h: 0.2, d: 0.02, roll: c[2], color: "#5a0f16" }); }
            } else if color != "odd" { solid_goo(#{ x: -0.3, y: 1.12, z: -0.02, w: 0.42, h: 0.38, color: "goo", mood: "joy", turn: 10 }); }
            end_model();
        }
        let hit = (this.sides[s].boards[i].glow ?? 0.0) > this.time;
        solid_model("sign " + color, #{ x: s * 4.84 - 2.42, y: 0, z: -this.sides[s].boards[i].at - if hit { 0.1 } else { 0.0 }, size: if hit { 1.06 } else { 1.0 } });
    }
}
fn sign_color(what, n, s) { switch what { "goos" | "flip" => if n < 0 { "bad" } else if s == 0 { "good" } else { "gold" }, "double" => "double", _ => "odd" } }

// A gate has two leaves at a corner, on one post. While it's shut, one leaf closes the side lane and the other stands along the
// middle. Turned, the first stands along the side lane, and the other holds back half of the middle
fn draw_gate(s) {
    let g = this.sides[s]; let line = line(); let x = s * 3.2 - 1.6;
    if g.none { if model("closed") { for k in 0..4 { solid_block(#{ x: 0, y: 0.25 + k * 0.24, z: 0, w: 1.6, h: 0.14, d: 0.12, round: 0.04, color: "door" }); } for k in 0..4 { solid_block(#{ x: k * 0.46 - 0.69, y: 0.6, z: 0.08, w: 0.1, h: 1.15, d: 0.1, color: "steel" }); } end_model(); } solid_model("closed", #{ x: s * 4.84 - 2.42, y: 0, z: -line }); return; }
    // How close it is to swinging, as one of four steps, so each is made once
    let part = if g.open { g.hold / g.holds } else { g.hp / g.most }; let hot = limit(((1.0 - part) * 4.0).floor().to_int(), 0, 3); let name = "gate" + s + hot;
    if model(name) { gate_leaves(s, hot / 3.0); end_model(); }
    // (It shakes while it's hit, or pushed at)
    let shake = if g.open && g.turn > 0.95 && g.hold < g.holds { sin(this.time * 40.0) * 1.6 } else { 0.0 }; let t = g.turn; let ease = t * t * (3.0 - 2.0 * t);
    solid_model(name, #{ x: x, y: 0, z: -line, turn: (ease * 90.0) * if s == 0 { -1.0 } else { 1.0 } + shake });
}
fn gate_leaves(s, hot) {
    let way = s * 2 - 1; let plate = mix(paint("door"), "#ff5a1f", hot * hot * 0.8);
    // The one across the side lane, and the one that points away from you, longer, for the middle
    for k in 0..2 {
        let far = if k == 0 { 0.82 } else { 0.76 }; let long = if k == 0 { 1.5 } else { 1.42 }; let x = if k == 0 { way * far } else { 0.0 }; let z = if k == 0 { 0.0 } else { -far }; let w = if k == 0 { long } else { 0.16 }; let d = if k == 0 { 0.16 } else { long };
        solid_block(#{ x: x, y: 0.54, z: z, w: w, h: 0.98, d: d, round: 0.04, color: plate });
        for e in [0.1, 0.98] { for n in 0..6 { let along = 0.18 + n * 0.25; solid_block(#{ x: if k == 0 { way * along } else { 0.0 }, y: e, z: if k == 0 { 0.0 } else { -along }, w: if k == 0 { 0.25 } else { 0.2 }, h: 0.13, d: if k == 0 { 0.2 } else { 0.25 }, color: if n % 2 == 0 { "star" } else { "#2a2536" } }); } }
        solid_can(#{ x: if k == 0 { way * 1.56 } else { 0.0 }, y: 0.56, z: if k == 0 { 0.0 } else { -1.48 }, w: 0.17, h: 1.12, color: "steel" });
    }
    solid_can(#{ x: 0, y: 0.6, z: 0, w: 0.44, h: 0.16, color: "star" }); solid_can(#{ x: 0, y: 1.05, z: 0, w: 0.44, h: 0.16, color: "star" });
}

fn draw_sticky() {
    if this.slow <= 0.0 { return; }
    if model("sticky") {
        for k in 0..16 { let w = 0.7 + luck(k * 3 + 2) * 1.1; solid_can(#{ x: (k % 4 - 1.5) * 1.35 + (luck(k + 5) - 0.5) * 0.8, y: 0.03 + k * 0.002, z: -2.4 - (k / 4) * 1.5 - luck(k + 40) * 0.9, w: w, h: 0.07, d: w * 0.72, round: 0.03, color: "slime", look: "jelly" }); }
        for k in 0..12 { solid_ball(#{ x: (luck(k + 60) - 0.5) * 5.4, y: 0.06, z: -2.2 - luck(k + 80) * 6.0, size: 0.14 + luck(k + 90) * 0.12, color: "slime", look: "jelly" }); }
        end_model();
    }
    solid_model("sticky", #{ x: 0, y: -0.12 * (1.0 - limit(this.slow, 0.0, 1.0)), z: 0 });
}

// Your goos, up to forty of them beside each other. With more, they stand on each other's heads, two high, then three, and those on
// top of more than four wear a crown. All look the same from behind, so each is one of a few models
// (Of those in the middle of the others only the upper ones can be seen)
fn make_mine(mood, color, high, from) {
    for k in from..min(high, 4) {
        let top = k == min(high, 4) - 1;
        solid_goo(#{ x: (k % 2) * 0.05 - 0.02, y: k * 0.4, z: 0, w: 0.5 - k * 0.03, h: 0.52 - k * 0.02, color: if k % 2 == 0 { color } else { mix(paint(color), "#ffffff", 0.3) }, mood: mood, wears: if top && high > 4 { ["crown"] } else { [] } });
    }
}
fn draw_squad() {
    let all = this.count.round().to_int(); let many = min(all, most_shown()); let won = this.phase == "won"; if many <= 0 { return; }
    let mood = if won { "joy" } else if this.cold > 0.0 { "worried" } else { "happy" }; let color = if this.cold > 0.0 { "ice" } else { "goo" };
    let highs = []; if this.places.len() != many { let close = squad_close(many); this.places = []; for i in 0..many { this.places.push(squad_place(i, close)); } }
    for i in 0..many { highs.push(min((all - i - 1) / most_shown() + 1, 5)); }
    for again in 0..2 { for n in highs[many - 1]..=highs[0] { if model("mine " + mood + n) { make_mine(mood, color, n, 0); end_model(); } if n > 2 && all >= 200 && model("amid " + mood + n) { make_mine(mood, color, n, min(n, 4) - 2); end_model(); } } }
    let names = []; for i in 0..many { names.push((if highs[i] > 2 && i < many * 2 / 5 && all >= 200 && !won { "amid " } else { "mine " }) + mood + highs[i]); } let me = this.x; let time = this.time; let turn = if won { 0.0 } else { 180.0 };
    for i in 0..many {
        let place = this.places[i]; let x = limit(me + place[0], -3.05, 3.05);
        // It leaps a little with its own throw
        let threw = (time - this.threw[i]) * 5.0; let kick = if threw < 1.0 { 1.0 - threw } else { 0.0 };
        let hop = if won { abs(sin(time * 7.0 + i)) * 0.4 } else { abs(sin(time * 6.5 + i * 1.9)) * 0.06 + kick * 0.14 };
        solid_model(names[i], #{ x: x, y: hop, z: place[1] - kick * 0.1, turn: turn });
    }
    // Those who join run in from their sign
    if this.runs.len() > 0 { make_flung(); }
    for one in this.runs { let t = max(one.t, 0.0); solid_model("runner", #{ x: one.x + (this.x - one.x) * t, y: abs(sin(t * 9.0)) * 0.35, z: -one.at * (1.0 - t), turn: 20.0 - t * 40.0 }); }
    // A ring of light when more join, and a red one when somebody is lost
    let glow = max(this.boost, this.ouch); if glow > 0.0 { let w = this.squad_wide() * 2.0 + 1.6 - glow; solid_can(#{ x: this.x, y: 0.035, z: 0.0, w: w, h: 0.04, d: w, color: fade(if this.ouch > 0.0 { "bad" } else { "star" }, min(glow * 1.6, 0.75)), look: "glow" }); }
}

// Every berry was thrown by one goo, and is one that hits. It goes over a gate that's turned
fn draw_berries() {
    let big = this.big > 0.0; let color = if big { "hot" } else { "berry" }; let tail = this.shots.len() < 28; let name = "berry" + big + tail;
    if model(name) {
        let size = if big { 0.36 } else { 0.24 };
        solid_ball(#{ x: 0, y: 0, z: 0, size: size, color: color, look: "glow" }); if tail { solid_ball(#{ x: 0, y: -0.02, z: size * 1.3, w: size * 0.4, h: size * 0.4, d: size * 2.6, color: fade("light", 0.45), look: "glow" }); }
        end_model();
    }
    let line = line();
    for i in 0..this.shots.len() {
        let at = this.shots[i].at; let x = this.shots[i].x; let up = 0.5;
        if abs(x) < 1.55 && abs(at - line) < 1.8 && this.sides[if x < 0.0 { 0 } else { 1 }].turn > 0.3 { up += (1.8 - abs(at - line)) * 0.6; }
        solid_model(name, #{ x: x, y: up, z: -at, size: 1.0 + min(this.shots[i].power - 1, 6) * 0.08 });
    }
}
// Whatever flies off, made once. (The engine forgets every model when it has too many, which may be while these are made, so it
// goes over them twice)
fn make_flung() { for again in 0..2 { make_flung_once(); } }
fn make_flung_once() {
    if model("flung goo") { solid_goo(#{ x: 0, y: -0.25, z: 0, w: 0.47, h: 0.5, color: "popped", eyes: "round", mood: "dizzy" }); end_model(); }
    if model("jumps") { solid_goo(#{ x: 0, y: 0, z: 0, w: 0.5, h: 0.56, color: "foe", eyes: "round", mood: "angry" }); end_model(); }
    if model("runner") { solid_goo(#{ x: 0, y: 0, z: 0, w: 0.5, h: 0.52, color: "goo", mood: "joy" }); end_model(); }
    if model("flung mine") { solid_goo(#{ x: 0, y: -0.25, z: 0, w: 0.5, h: 0.52, color: "goo", mood: "dizzy" }); end_model(); }
    if model("flung b") { solid_ball(#{ x: 0, y: 0, z: 0, w: 0.4, h: 0.3, d: 0.4, color: "good" }); solid_ball(#{ x: 0, y: 0.18, z: 0, size: 0.14, color: "light" }); end_model(); }
    if model("flung a") { solid_ball(#{ x: 0, y: 0, z: 0, w: 0.44, h: 0.32, d: 0.44, color: "gold" }); solid_can(#{ x: 0, y: -0.08, z: 0, w: 0.52, h: 0.05, color: "gold" }); end_model(); }
    if model("flung t") { solid_can(#{ x: 0, y: 0.1, z: 0, w: 0.28, h: 0.34, color: "#2a2536" }); solid_can(#{ x: 0, y: -0.08, z: 0, w: 0.5, h: 0.05, color: "#2a2536" }); end_model(); }
    if model("flung shield") { solid_can(#{ x: 0, y: 0, z: 0, w: 0.42, h: 0.07, tilt: 90, color: "steel" }); solid_ball(#{ x: 0, y: 0, z: 0.05, size: 0.15, color: "gold" }); end_model(); }
}
// Those that were hit, flying off
fn draw_flung() {
    if this.flung.len() == 0 { return; }
    make_flung();
    for f in this.flung { let t = f.t; solid_model("flung " + f.what, #{ x: f.x + f.way * t, y: 0.5 + t * 5.2 - t * t * 8.0, z: -f.at - t * 2.5, roll: t * 700.0 * if f.way > 0.0 { -1.0 } else { 1.0 }, size: 1.0 - t * 0.9 }); }
}

// A cart with a barrel that's about to burst, and a cage on wheels with friends in it
fn draw_thing(kind, x, at) {
    if model("thing " + kind) {
        solid_block(#{ x: 0, y: 0.2, z: 0, w: 1.0, h: 0.12, d: 0.8, round: 0.03, color: "trunk", look: "wood" });
        for i in [-1, 1] { for k in [-1, 1] { solid_can(#{ x: i * 0.52, y: 0.16, z: k * 0.28, w: 0.3, h: 0.08, roll: 90, color: "steel" }); } }
        if kind == "B" {
            solid_can(#{ x: 0, y: 0.72, z: 0, w: 0.86, h: 0.92, round: 0.12, color: "fizz" });
            for y in [0.42, 1.02] { solid_can(#{ x: 0, y: y, z: 0, w: 0.92, h: 0.1, color: "steel" }); }
            solid_can(#{ x: 0, y: 1.24, z: 0, w: 0.2, h: 0.16, color: "light" });
            for k in 0..5 { solid_ball(#{ x: (luck(k + 3) - 0.5) * 0.5, y: 1.3 + luck(k + 8) * 0.3, z: (luck(k + 13) - 0.5) * 0.4, size: 0.1 + luck(k) * 0.1, color: fade("light", 0.8), look: "jelly" }); }
        } else {
            for k in 0..3 { solid_goo(#{ x: k * 0.27 - 0.27, y: 0.26, z: (k % 2) * 0.16 - 0.08, w: 0.36, h: 0.44, color: "#ff9fb0", eyes: "round", mood: if k == 1 { "joy" } else { "worried" }, wears: if k == 1 { ["scarf"] } else { [] } }); }
            for k in 0..5 { for z in [-0.38, 0.38] { solid_can(#{ x: k * 0.24 - 0.48, y: 0.72, z: z, w: 0.06, h: 0.95, color: "star" }); } }
            solid_block(#{ x: 0, y: 1.22, z: 0, w: 1.08, h: 0.1, d: 0.88, round: 0.03, color: "star" });
        }
        end_model();
    }
    solid_model("thing " + kind, #{ x: x, y: 0, z: -at, size: 1.15 });
}
fn draw_more() {
    if this.arch != () {
        let left = this.arch.hp / this.arch.most; let hit = this.arch.glow > this.time; let at = arch_at();
        if model("arch") {
            for i in [-1, 1] { solid_can(#{ x: i * 1.4, y: 0.85, z: 0, w: 0.24, h: 1.8, color: "arch" }); solid_ball(#{ x: i * 1.4, y: 1.8, z: 0, size: 0.36, color: "star" }); }
            solid_block(#{ x: 0, y: 1.72, z: 0, w: 2.9, h: 0.26, d: 0.26, round: 0.1, color: "arch" }); end_model();
        }
        solid_model("arch", #{ x: 0, y: 0, z: -at });
        solid_block(#{ x: 0, y: 0.85, z: -at, w: 2.6, h: 1.55, d: 0.08, round: 0.03, color: fade(if hit { "#ffffff" } else { "arch" }, 0.22 + left * 0.3), look: "jelly" });
    }
    // The part of the bridge that folds down: the water shows, and its two halves hang at the sides
    if this.fold > 0.0 {
        let open = min(this.fold * 4.0, 1.0); let mid = (drop_from() + drop_to()) / 2.0; let long = drop_to() - drop_from();
        solid_block(#{ x: 0, y: 0.03, z: -mid, w: 2.9 * open, h: 0.05, d: long, color: "sea" + this.bridge });
        for i in [-1, 1] { solid_block(#{ x: i * 1.45, y: 0.05, z: -mid, w: 0.14, h: 0.16, d: long, color: "trunk", look: "wood" }); }
        for z in [drop_from(), drop_to()] { solid_block(#{ x: 0, y: 0.05, z: -z, w: 3.0, h: 0.12, d: 0.16, color: "star" }); }
    }
    for i in 0..this.helpers.len() {
        let one = this.helpers[i]; let jump = max(1.0 - (helper_every(one.kind) - one.t) * 3.0, 0.0);
        solid_goo(#{ name: "helper " + one.kind, x: helper_x(i), y: 0.5 + jump * 0.4, z: -helper_at(i), w: 0.8, h: 0.85, turn: if helper_x(i) < 0.0 { 40 } else { -40 }, color: helper_color(one.kind), mood: "joy", wears: helper_wears(one.kind) });
    }
    for one in this.lobs {
        if one.kind == "arc" { let t = one.t / 0.9; solid_ball(#{ x: one.from + (one.x - one.from) * t, y: 0.8 + sin(t * 180.0 * 0.01745) * 3.4, z: -one.start - (one.at - one.start) * t, size: 0.6, color: "melon" }); solid_can(#{ x: one.x, y: 0.04, z: -one.at, w: 1.9, h: 0.03, color: fade("light", 0.25) }); }
        else { solid_ball(#{ x: one.x, y: 0.45, z: -one.at, size: 0.9, tilt: -one.at * 120.0, color: "steel", look: "rock", seed: 2 }); }
    }
    for one in this.blasts { let w = 1.0 + one.t * 3.6; solid_can(#{ x: one.x, y: 0.06, z: -one.at, w: w, h: 0.05, d: w, color: fade("fizz", 0.8 * (1.0 - one.t)), look: "glow" }); }
}
fn helper_color(kind) { switch kind { "arc" => "melon", "ice" => "ice", _ => "steel" } }
fn helper_wears(kind) { switch kind { "arc" => ["chef_hat"], "ice" => ["scarf"], _ => ["helmet"] } }
fn draw_helper_word(kind, x, at) { words_at(switch kind { "arc" => "Melons", "ice" => "Ice", _ => "Balls" }, x, 0.74, at - 0.08, 0.5, 0.1, "light"); }

fn words_at(words, x, y, at, size, most, color) {
    let spot = on_screen(x, y, -at); if spot == () || spot.y > view_height() + 0.1 { return; }
    let s = min(size / spot.far, most); text(words, spot.x + s * 0.03, spot.y + s * 0.05, s, "#1b1236a0"); text(words, spot.x, spot.y, s, color);
}

fn draw_words() {
    let line = line(); if this.launch != () { this.draw_launch_words(); } if this.charge != () { this.draw_charge_words(); }
    for s in 0..if this.launch != () || this.charge != () { 0 } else { 2 } {
        let i = this.sides[s].boards.len() - 1; let x = s * 4.84 - 2.42;
        while i >= 0 {
            let b = this.sides[s].boards[i]; i -= 1; if b.at > 16.0 { continue; }
            let word = switch b.what { "goos" => (if b.n > 0 { "+" } else { "" }) + b.n, "flip" => { let n = this.sign_now(b); (if n > 0 { "+" } else { "" }) + n } "arc" | "ice" | "roll" => { this.draw_helper_word(b.what, x, b.at); "" } "drop" => "Drop", "big" => "Big " + b.n, "slow" => "Slow " + b.n, "boom" => "Boom", "double" => "x2", _ => "" };
            words_at(word, x, 0.74, b.at - 0.08, if word.len() > 4 { 0.56 } else if word.len() > 3 { 0.66 } else if word.len() > 2 { 0.8 } else { 0.95 }, 0.12, "light");
        }
        let g = this.sides[s]; if g.none { continue; }
        if g.turn < 0.15 { words_at("" + max(g.hp, 0.0).ceiling().to_int(), x, 0.56, line - 0.18, 0.95, 0.12, "light"); }
        else if g.turn > 0.85 { words_at("" + max(g.hold, 0.0).ceiling().to_int(), s * 1.66 - 0.83, 0.56, line - 0.18, 0.95, 0.12, "light"); }
    }
    if this.arch != () { words_at("x2", 0.0, 1.2, arch_at() - 0.1, 0.9, 0.1, "light"); words_at("" + max(this.arch.hp, 0.0).ceiling().to_int(), 0.0, 0.55, arch_at() - 0.1, 0.8, 0.09, "star"); }
    // What a captain or the king still takes. It's farther up for those farther away, who are drawn first
    let r = this.packs.len() - 1;
    while r >= 0 {
        if !has_number(this.packs[r].kind) { r -= 1; continue; }
        let one = this.packs[r]; r -= 1; if is_thing(one.kind) { if one.at < 20.0 { words_at("" + one.hp.ceiling().to_int(), one.x, 0.85, one.at - 0.5, 0.8, 0.1, "light"); } continue; }
        let king = one.kind == "K"; let spot = on_screen(one.x, if king { 3.1 } else { 2.05 }, -one.at); if spot == () { continue; }
        let w = limit(if king { 4.0 } else { 2.2 } / spot.far, 0.12, 0.4); let size = limit(w * 0.26, 0.036, 0.075); let y = max(spot.y - 0.05, 0.225);
        rect(spot.x - w / 2.0 - 0.006, y - 0.006, w + 0.012, 0.042, 0.02, "#1b1236"); bar(one.hp / one.most, spot.x - w / 2.0, y, w, 0.03, "bad");
        let left = "" + max(one.hp, 0.0).ceiling().to_int(); text(left, spot.x + 0.003, y - size * 0.55 + 0.004, size, "#1b1236"); text(left, spot.x, y - size * 0.55, size, "light");
    }
    // How many you are. It counts up in gold or down in red, larger while it does, with how many came or went beside it
    let spot = on_screen(this.x, 0.0, 1.5 + this.squad_wide() * 0.5); if spot == () { return; }
    let n = this.count.round().to_int(); let words = "" + n; let news = this.news[0]; let fresh = this.news[1]; let size = 0.056 + limit(fresh - 0.7, 0.0, 0.6) * 0.045; let w = 0.03 + (words.len() + 0.6) * size * 0.62;
    let back = if fresh <= 0.3 { "button" } else if news < 0 { "bad" } else { "deep_gold" };
    let x = limit(spot.x, w / 2.0 + 0.02, 0.98 - w / 2.0); rect(x - w / 2.0, spot.y - size * 0.66, w, size * 1.32, size * 0.66, back); text(words, x, spot.y + 0.002, size, "light");
    if fresh > 0.0 {
        let says = if news > 0 { "+" + news } else { "" + news }; let big = if abs(news) > 9 { 0.085 } else { 0.07 }; let away = w / 2.0 + big * (0.36 + says.len() * 0.3); let at = if x + away + big > 0.98 { x - away } else { x + away }; let see = min(fresh * 2.5, 1.0);
        let wide = says.len() * big * 0.6 + 0.03; rect(at - wide / 2.0, spot.y - big * 0.62, wide, big * 1.24, big * 0.4, fade("#1b1236", see * 0.8)); text(says, at, spot.y + 0.002, big, fade(if news > 0 { "star" } else { "#ff8d80" }, see));
    }
}

fn draw_top() {
    draw_map_button(map_button());
    rect(0.03, 0.022, 0.8, 0.11, 0.05, paint("shade"));
    text(this.trek_name(), 0.2, 0.056, fits(this.trek_name(), 0.3, 0.042), paint("light"));
    // How much of the crowd is still to come, and the stars it's worth as it is now
    bar(1.0 - this.still_to_come() * 1.0 / this.all, 0.06, 0.085, 0.46, 0.028, paint("star"));
    let stars = if this.phase == "won" { this.stars } else { this.stars_now() }; for i in 0..3 { sign("star", 0.58 + i * 0.078, 0.042, 0.066, 0.07, if i < stars { "star" } else { fade("light", 0.2) }); }
}

fn draw() {
    this.catch_up();
    this.look(); let b = this.bridge;
    sky("sky" + b, "haze" + b); haze("haze" + b, 30.0, 62.0);
    if this.charge != () { this.draw_charge_land(); this.draw_charge(); } else { this.draw_land(); this.draw_bridge(); } this.draw_sticky(); if this.launch != () { this.draw_launch(); } else if this.charge == () { for s in 0..2 { this.draw_signs(s); this.draw_gate(s); } this.draw_packs(); this.draw_more(); this.draw_blow(); } this.draw_flung(); if this.phase == "won" && this.trek.level == trek_last() { this.draw_friends(); } this.draw_squad(); this.draw_berries();
    if this.on_map() { this.draw_trek(); return; }
    this.draw_words(); this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.phase == "run" {
        // The edges glow red while somebody is jumped at
        if this.ouch > 0.0 { for k in 1..11 { for left in [0.0, 1.0 - 0.009 * k] { rect(left, -1.0, 0.009 * k, view_height() + 2.0, 0.0, fade("bad", this.ouch * 0.28)); } } }
        if this.tip != "" { hint(this.tip, 0.18); }
        if this.title > 0.0 && this.trek.level <= trek_last() {
            let name = content("stands")[this.trek.level - 1].name; let size = fits(name, 0.8, 0.085) * (1.0 + max(this.title - 2.3, 0.0)); let see = min(this.title * 2.0, 1.0);
            text(name, 0.504, 0.955, size, fade("#1b1236", see)); text(name, 0.5, 0.95, size, fade("light", see));
        }
        if this.blow != () { hint("Out of the shadow!", 0.95); }
        return;
    }
    if this.wait > 0.0 { return; }
    let goos = counted(this.goos, "goo");
    if this.phase == "won" {
        this.draw_trek_end(#{ title: if this.trek.level % journey().each == 0 && this.trek.level <= trek_last() { "The bridge is safe!" } else { "You held it!" }, good: true, stars: this.stars, goo: "goo", says: if this.stars == 3 { goos + " still stand!" } else if this.helped { "Hold on without help for more stars" } else if this.charge != () { goos + " left over. Bring more for more stars" } else { "You lost " + this.lost + " of " + this.had + ". Lose fewer for more stars" } });
    } else { draw_card(#{ title: "Everybody's popped", good: false, goo: "goo", says: "Friends are coming to help. Go on from right here" }, lost_buttons()); }
}
// Whether the stand has only begun, and its gate isn't open yet
fn time_in() { this.waves == 0 && !this.sides[this.trek.level - 1].open && this.sides[this.trek.level - 1].most == this.sides[this.trek.level - 1].hp }
