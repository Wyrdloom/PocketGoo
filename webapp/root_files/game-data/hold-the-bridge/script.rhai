// Hold the Bridge. You stand on a bridge, and a crowd of red goos walks at you down the middle. Your goos throw by
// themselves at whatever is straight ahead, so where you stand is all you choose: the crowd in the middle, signs that bring a goo
// or two on the left, or gates on the right that hold much more, but take a while to break.
//
// `x` is where you are, from -2.6 to 2.6, and everything else has `at`, how far ahead of you it is. `ranks` are the rows of the
// crowd, nearest first: #{ kind, at, cells, left }, where `cells` has what each of its seven goos can still take. `queue` has those
// still to come, as [kind, pattern, room before it]. A king is a rank with `hp` and no cells.
//
// A level (in `stands`, or from make()) has the crowd in words:
//   r8 is eight rows, .4 is four steps of room, C is a captain, as much as six rows and alone in his own, and K is the bridge's king.
//   r walks and q is quick, and one throw pops them. A hat has to be knocked off first: b (a beanie) takes two throws in all, a (a
//   helmet) three, and t (a top hat) four. s has three with shields on one side, which take five.
//   After the number may be who is missing: l only the left four, g only the right four, m the middle three, e the two edges,
//   and o every other one.
// `gates` are "40:20", which takes 40 to break and has 20 goos behind it, or a word in place of the number: big (bigger throws),
// sticky (the crowd slows down), double (twice as many goos), boom (clears those closest), and wall (mends a wall). `pace` is how fast they walk, which is what
// makes a stand hard. `tough` and `grow` are for captains: how much they take, and how many times more at the back.
// `signs` how many goos a sign brings. `latch` is how many throws open the little gate before the signs, and `reds` makes every
// so manieth sign a red one, which takes goos away. Each throw that hits it makes it one better, until it brings as many.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#1b1840d8" } }
fn journey() {
    let pages = []; for b in content("bridges") { pages.push(b.name); }
    #{ pages: pages, each: 6, names: "stands", called: "Stand", wild: "Long Night", more: "Long Nights", daily: false, back: "Back" }
}

fn start(puzzle) {
    let game = #{
        trek: new_trek(), told: [], talk: [], said: 0, stick: (), pull: [0.0, 0.0], phase: "run", time: 0.0, wait: 0.0, bridge: 0,
        x: 0.0, to: 0.0, from: (), goos: 5, power: 1, fire: 0.0, shots: [], ranks: [], queue: [], all: 1, tough: 1.0, grow: 1.0,
        gates: [], gate: 0, near: 0.0, boards: [], sign: 1, next_sign: 0.0, latch: 0, most_latch: 1, reds: 0, made: 0, boost: 0.0, flung: [], dealt: 0.0, deal: 0.0, title: 0.0, row: 0, walls: 3, sticky: 0.0, cold: 0.0, king_hp: 0,
        blow: (), rest: 3.0, dizzy: 0.0, helped: false, stars: 0, hurt: 0.0, harder: 1.0, lost_at: 0, rush: 0.0, surge: 0.0, waves: 0, pace: 1.0, load: 0.0, thrown: 0, front: [], rung: 0.0
    };
    game.begin(1);
    game
}

/* ---- Levels ---- */

fn lane_x() { 2.35 }
fn reach() { 2.6 }
// The lane a place is in: 0 the signs, 1 the crowd, 2 the gates
fn lane_of(x) { if x < -1.62 { 0 } else if x > 1.62 { 2 } else { 1 } }

// Where the seven of a row stand, from the middle
fn cell_x(i) { (i - 3) * 0.42 }
fn cells_of(kind, pattern, turn) {
    let all = [];
    for i in 0..7 {
        let on = switch pattern { "l" => i < 4, "g" => i > 2, "m" => i > 1 && i < 5, "e" => i < 2 || i > 4, "o" => i % 2 == 0, _ => true };
        // (Shields go to one side and then to the other)
        let shield = kind == "s" && if turn % 2 == 0 { i < 3 } else { i > 3 };
        all.push(if !on { 0 } else if shield { 5 } else { switch kind { "b" => 2, "a" => 3, "t" => 4, _ => 1 } });
    }
    all
}

// The words of a crowd as rows
fn rows_of(words) {
    let all = []; let room = 0.0;
    for word in words.split(" ") {
        if word == "" { continue; }
        let kind = word[0].to_string();
        if kind == "." { room = parse_float(word.sub_string(1)); continue; }
        if kind == "K" { all.push(["K", "", room + 3.0]); room = 3.0; continue; }
        if kind == "C" { all.push(["C", "", room + 1.4]); room = 1.0; continue; }
        let last = word[word.len() - 1].to_string(); let pattern = if "lgmeo".contains(last) { last } else { "" };
        let many = parse_int(word.sub_string(1, word.len() - 1 - pattern.len()));
        for i in 0..many { all.push([kind, pattern, 0.6 + if i == 0 { room } else { 0.0 }]); }
        room = 0.0;
    }
    all
}

// A level of the long nights: groups of any kind and shape, and gates that keep up with them
fn make(plan) {
    let words = "b8"; let kinds = ["r", "b", "a", "q", "s", "b", "a", "t"]; let shapes = ["", "", "l", "g", "m", "e", "o"]; let was = ""; let rows = 8;
    while rows < 86 {
        let kind = kinds[random(kinds.len())]; if kind == was { kind = "b"; } was = kind;
        let many = switch kind { "a" => 5 + random(4), "s" => 2 + random(2), "t" => 2 + random(2), "q" => 8 + random(6), _ => 11 + random(8) };
        let shape = if kind == "s" || kind == "t" { "" } else { shapes[random(shapes.len())] };
        words += (if kind == "q" { " .5 " } else { " .3 " }) + kind + many + shape; rows += many;
        if (rows > 32 && rows - many <= 32) || (rows > 66 && rows - many <= 66) { words += " C"; }
        if plan.king && rows > 52 { words += " .6 K .4"; plan.king = false; }
    }
    // Whatever they drew, a night comes at you with about as many hats and heads a second as any other
    let all = rows_of(words); let total = 0.0; let i = 0;
    for row in all { i += 1; if !is_big(row[0]) { for c in cells_of(row[0], row[1], i) { total += c; } } }
    let gates = []; let price = 140.0; let other = ["boom", "sticky", "wall"][random(3)]; let more = 30;
    // (Bigger throws count for so much that every night has them, first or second)
    let extra = if random(2) == 0 { ["big", other, "double", "big"] } else { [other, "big", "double", "big"] };
    for i in 0..8 {
        let gift = if i % 2 == 0 { "" + (more + random(6)) } else { extra[i / 2] };
        gates.push(((price / 10.0).round() * 10).to_int() + ":" + gift); price *= 1.6; if i % 2 == 0 { more = more * 3 / 2; }
    }
    #{ name: "", crowd: words, gates: gates, pace: (1.0 + plan.hard * 0.1) * 10.8 * all.len() / total, tough: 6.0 + plan.hard * 4.0, grow: 40, signs: 2, goos: 20, king: 130000, latch: 12, reds: 5, bridge: random(4) }
}

fn begin(n) {
    let plan = make_level(n);
    // (Each time a level is lost, the crowd takes a little less, until it's won)
    if this.lost_at != 0 && this.lost_at != n { this.harder = 1.0; this.lost_at = 0; }
    this.bridge = plan.bridge ?? min(trek_page(n), 3);
    this.phase = "run"; this.wait = 0.0; this.helped = false; this.stars = 0;
    this.x = 0.0; this.to = 0.0; this.from = (); this.goos = plan.goos ?? 5; this.power = 1; this.fire = 0.0; this.shots = []; this.tough = (plan.tough ?? 1) * this.harder; this.pace = (plan.pace ?? 1) * this.harder; this.load = 0.0; this.thrown = 0; this.rung = 0.0; this.grow = (plan.grow ?? 6) * 1.0;
    this.queue = rows_of(plan.crowd); this.all = this.queue.len(); this.ranks = [];
    this.gates = []; for g in plan.gates { let part = g.split(":"); let hp = parse_int(part[0]); this.gates.push(#{ hp: hp * 1.0, most: hp * 1.0, gift: part[1] }); }
    this.gate = 0; this.near = 0.0; this.more_gates();
    // (The farther you've come, the faster they run when they're far away)
    this.rush = 0.2 + min(n, 24) * 0.006; this.surge = 0.0; this.waves = 0;
    // (Signs are on their way already, or the first would take seven seconds)
    this.boards = []; this.made = 0; this.reds = plan.reds ?? 0; this.latch = plan.latch ?? 0; this.most_latch = max(this.latch, 1); this.sign = plan.signs ?? 1;
    for i in 0..10 { this.add_board(5.5 + i * 2.05); }
    this.boost = 0.0; this.flung = []; this.dealt = 0.0; this.deal = 0.0; this.title = 2.6;
    this.next_sign = 0.6; this.row = 0;
    this.walls = 3; this.sticky = 0.0; this.cold = 0.0; this.king_hp = (plan.king ?? 0) * this.harder; this.blow = (); this.rest = 3.0; this.dizzy = 0.0; this.hurt = 0.0;
    // (The first are far enough away to look around)
    this.fill_up(17.0);
    if n <= trek_last() { this.tell("s" + n); }
}

// There's always another gate behind the last, dearer than it
fn more_gates() {
    while this.gates.len() < this.gate + 7 {
        let n = this.gates.len(); let last = this.gates[n - 1]; let most = 20;
        for g in this.gates { if g.gift[0] >= '0' && g.gift[0] <= '9' { most = max(most, parse_int(g.gift)); } }
        let word = "0123456789".contains(last.gift[0]); let hp = (last.most * 0.17).round() * 10.0;
        this.gates.push(#{ hp: hp, most: hp, gift: if word { ["boom", "big", "sticky", "wall"][(n / 2) % 4] } else { "" + (most * 5 / 4) } });
    }
}

// One more sign. It brings more when there are more of you, and a red one takes more too
fn add_board(at) {
    this.made += 1; let red = this.reds > 0 && this.made % this.reds == 0; let n = if red { limit(this.goos / 6, 6 + min(this.bridge, 3) * 3, 60) } else { max(this.sign, this.goos / 30) };
    this.boards.push(#{ at: at, n: if red { -n } else { n }, most: if red { n } else { 0 } });
}
// A captain or the king: somebody with a number, and not a row
fn is_big(kind) { kind == "K" || kind == "C" }

// (A game kept from before it had captains, red signs, and a crowd that runs begins its stand again)
fn catch_up() { if this.boards == () || this.rush == () || this.pace == () || this.rung == () { this.said = 0; this.harder = this.harder ?? 1.0; this.begin(max(this.trek.level, 1)); } }

// Rows come in from the far end of the bridge as there's room for them
fn fill_up(first) {
    while this.queue.len() > 0 {
        let next = this.queue[0];
        let at = if this.ranks.len() == 0 { max(first, 17.0) } else { this.ranks[this.ranks.len() - 1].at + next[2] };
        if at > 34.0 || this.ranks.len() >= 46 { return; }
        this.queue.remove(0);
        if next[0] == "K" { this.ranks.push(#{ kind: "K", at: max(at, 22.0), hp: this.king_hp * 1.0, most: this.king_hp * 1.0, left: 1 }); continue; }
        // (Those further back are bigger, and take more)
        let part = 1.0 - this.queue.len() * 1.0 / this.all; let tough = this.tough * (1.0 + (this.grow - 1.0) * part * sqrt(part));
        if next[0] == "C" { let hp = tough * 42.0; this.ranks.push(#{ kind: "C", at: at, hp: hp, most: hp, left: 1 }); continue; }
        let cells = cells_of(next[0], next[1], this.queue.len()); let left = 0;
        for c in cells { if c > 0 { left += 1; } }
        this.ranks.push(#{ kind: next[0], at: at, cells: cells, left: left, size: 0.88 + part * 0.24 });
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

// On from where the last wall fell: all of them are up again, and friends come to help. It's worth one star then
fn carry_on() {
    this.helped = true; this.phase = "run"; this.walls = 3; this.wait = 0.0; this.from = (); this.blow = (); this.rest = 3.0;
    this.goos = this.goos + max(this.goos / 2, 10); this.push_back(13.0);
    rise("+" + max(this.goos / 3, 10), 0.5, 0.95, 0.12, "gold"); sound("friend");
}

/* ---- The crowd ---- */

// Nobody of the crowd stays closer than this
fn push_back(room) {
    if this.ranks.len() == 0 { return; }
    let by = room - this.ranks[0].at;
    if by > 0.0 { for i in 0..this.ranks.len() { this.ranks[i].at += by; } }
}
fn burst_at(x, up, at, color, many) { this.look(); let spot = on_screen(x, up, -at); if spot != () { burst(spot.x, spot.y, color, many); } }
fn say_at(words, x, up, at, size, color) { this.look(); rise_at(words, x, up, -at, size, color); }

// One throw at the crowd. The first in its column loses a hat or pops, and with bigger throws so do those behind it. A captain or
// the king takes `power`, what this throw is worth of all of you
fn hit_crowd(x, far, power) {
    let c = limit((x / 0.42 + 3.0).round(), 0.0, 6.0).to_int(); let knocks = this.power; let hits = false;
    // (Most throws are still on their way, and `front` says so without looking at every row)
    let i = this.front[c]; if i >= this.ranks.len() || this.ranks[i].at > far + 0.45 { return false; }
    while i < this.ranks.len() && this.ranks[i].at <= far + 0.45 && knocks > 0 {
        if is_big(this.ranks[i].kind) {
            hits = true;
            let king = this.ranks[i].kind == "K"; let does = if king && this.dizzy > 0.0 { power * 2 } else { power }; this.hurt = 0.12;
            this.ranks[i].hp -= does; this.dealt += does;
            if this.pops < 6 { this.pops += 1; this.burst_at(x, 0.8, this.ranks[i].at - 0.8, "star", 3); }
            // (What the throws took goes up as a number, a few times a second)
            if this.deal <= 0.0 { this.say_at("-" + max(this.dealt.round().to_int(), 1), (luck(this.time * 97.0) - 0.5) * 1.8, 1.5, this.ranks[i].at - 0.8, 0.06, if king && this.dizzy > 0.0 { "gold" } else { "light" }); this.dealt = 0.0; this.deal = 0.3; }
            if this.ranks[i].hp <= 0 { if king { this.king_falls(i); } else { this.captain_falls(i); } }
            break;
        }
        let had = this.ranks[i].cells[c];
        if had <= 0 { i += 1; continue; }
        hits = true;
        let took = min(had, knocks); knocks -= took; this.ranks[i].cells[c] = had - took; this.ranks[i].look = (); let at = this.ranks[i].at;
        if took < had {
            // The hat flies off with the last knock before the pop, and any knock before that rings and sparks
            let off = had - took == 1; if this.pops < 6 { this.pops += 1; this.burst_at(cell_x(c), 0.7, at, "star", if off { 5 } else { 3 }); }
            if off { this.fling(cell_x(c), at, if this.ranks[i].kind == "s" { "shield" } else { this.ranks[i].kind }); }
            this.ring(if off { "hat" } else { "clank" }); break;
        }
        this.ranks[i].left -= 1; this.fling(cell_x(c), at, "goo"); this.ring("pop");
        if this.pops < 6 { this.pops += 1; this.burst_at(cell_x(c), 0.4, at, "foe", 5); }
        if this.ranks[i].left == 0 { this.ranks.remove(i); } else { i += 1; }
    }
    this.find_front();
    hits
}

// The sound of a hit, at most fifteen times a second however many there are
fn ring(name) { if this.time >= this.rung { this.rung = this.time + 0.066; sound(name); } }

// One that's popped flies off, tumbling, and so does a hat
fn fling(x, at, what) { if this.flung.len() < 24 { this.flung.push(#{ x: x, at: at, what: what, t: 0.0, way: (luck(at * 31.0 + x * 7.0) - 0.5) * 5.0 }); } }

fn captain_falls(i) {
    let at = this.ranks[i].at; this.ranks.remove(i); shake(0.35); sound("good"); this.dealt = 0.0;
    this.burst_at(0.0, 0.9, at, "foe", 26); this.burst_at(0.0, 0.9, at, "gold", 12); this.say_at("Captain down!", 0.0, 1.8, at, 0.08, "gold");
}

fn king_falls(i) {
    this.burst_at(0.0, 1.2, this.ranks[i].at, this.bridge_now().king, 40); this.ranks.remove(i); this.blow = (); this.dizzy = 0.0;
    shake(0.6); sound("win"); fireworks(["gold", "goo", "foe", "gold"], 0.45);
}

// The first row is at the wall
fn wall_breaks() {
    this.walls -= 1; shake(0.7); sound("bad");
    this.burst_at(-0.7, 0.5, 1.2, "wall", 20); this.burst_at(0.7, 0.5, 1.2, "wall", 20);
    if this.walls <= 0 { this.phase = "lost"; this.lost_at = this.trek.level; this.harder = max(this.harder * 0.88, 0.5); this.wait = 1.0; this.from = (); sound("lose"); return; }
    // The wall takes those in front down with it, and you fall back to the next
    let i = 0; while i < this.ranks.len() { if !is_big(this.ranks[i].kind) && this.ranks[i].at < 5.0 { this.ranks.remove(i); } else { i += 1; } }
    this.push_back(11.0); this.blow = (); this.rest = max(this.rest, 2.5);
    rise(if this.walls == 1 { "Last wall!" } else { "Back to the next wall!" }, 0.5, 0.75, 0.075, "light");
}

/* ---- What helps ---- */

fn give(gift) {
    let x = lane_x();
    switch gift {
        "big" => { this.power += 1; this.say_at("Bigger throws!", 0.0, 1.0, 1.0, 0.075, "gold"); }
        "sticky" => { this.sticky = 8.0; this.say_at("Sticky!", 0.0, 1.0, 5.0, 0.09, "gold"); }
        "boom" => {
            let i = 0; let many = 0;
            while i < this.ranks.len() && many < 9 { if is_big(this.ranks[i].kind) { this.ranks[i].hp = max(this.ranks[i].hp - this.ranks[i].most / if this.ranks[i].kind == "K" { 8.0 } else { 2.0 }, 1.0); break; } if many % 2 == 0 { this.burst_at((many % 4 - 1) * 0.8, 0.4, this.ranks[i].at, "foe", 12); } this.ranks.remove(i); many += 1; }
            shake(0.6); this.say_at("Boom!", 0.0, 1.5, 7.0, 0.13, "gold");
        }
        "double" => { this.goos *= 2; this.say_at("x2", 0.0, 1.8, 0.0, 0.2, "gold"); }
        "wall" => { if this.walls < 3 { this.walls += 1; } else { this.goos += 5; } this.say_at(if this.walls < 3 { "Wall mended!" } else { "Walls are up!" }, 0.0, 1.0, 1.0, 0.075, "gold"); }
        _ => { let n = parse_int(gift); this.goos += n; this.say_at("+" + n, 0.0, 1.6, 0.0, 0.14, "gold"); }
    }
    this.boost = 0.7; sound("good"); this.burst_at(x, 0.8, 4.0, "gold", 26);
}

fn hit_gate(power) {
    if this.gate >= this.gates.len() { return false; }
    this.gates[this.gate].hp -= power; this.ring("clank");
    if this.gates[this.gate].hp <= 0 { let gift = this.gates[this.gate].gift; this.gate += 1; this.more_gates(); this.near = 3.4; this.give(gift); }
    true
}

// The little gate before the signs counts throws, and so does a red sign, however many goos threw them
fn hit_boards(far) {
    if this.latch > 0 {
        if far < 4.6 { return false; }
        this.latch -= 1; sound("clank");
        if this.latch == 0 { sound("good"); shake(0.2); this.burst_at(-lane_x(), 0.6, 4.6, "gold", 16); }
        return true;
    }
    for i in 0..this.boards.len() {
        let b = this.boards[i]; if b.at > far || b.at > 19.0 { return false; }
        if b.at > 0.8 && b.at > far - 1.6 && b.n < b.most {
            this.boards[i].n = if b.n == -1 { 1 } else { b.n + 1 };
            if b.n == -1 { sound("good"); this.burst_at(-lane_x(), 0.7, b.at, "good", 12); } else { sound("clank"); }
            return true;
        }
    }
    false
}

/* ---- Kings: a shadow falls on a lane, and whoever still stands there when he lands loses some goos. One who misses is dizzy, and
   then every hit counts twice. `blow` is #{ left, lanes }. ---- */

fn king_acts(seconds, king) {
    this.dizzy = max(this.dizzy - seconds, 0.0);
    if this.blow == () {
        this.rest -= seconds;
        if this.rest > 0.0 || king.at > 26.0 { return; }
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
        let lost = min(max(this.goos / 7, 1), this.goos - 1); this.goos -= lost;
        if lost > 0 { this.say_at("-" + lost, this.x, 1.5, 0.0, 0.11, "bad"); }
        // (The third leaves you too cold to throw for a moment)
        if this.bridge == 2 { this.cold = 1.6; this.say_at("Brrr!", this.x, 2.4, 0.0, 0.08, "light"); }
        sound("bad");
    } else { this.dizzy = 2.4; this.say_at("Missed!", 0.0, 3.2, king.at, 0.09, "gold"); }
}

/* ---- Each moment ---- */

fn on_frame(seconds) {
    this.catch_up();
    if demo() {
        if this.demo_trek(seconds, 4, this.phase != "run") { return true; }
        if this.phase == "run" { this.demo_play(min(seconds, 0.05)); }
    }
    if this.talk_frame(seconds) { return true; }
    if this.on_map() { return this.trek_ahead(); }
    seconds = min(seconds, 0.05); this.time += seconds; this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "run" { if this.phase == "won" { this.trek_ahead(); } return true; }
    let way = (if held("ArrowRight") || held("d") { 1.0 } else { 0.0 }) - (if held("ArrowLeft") || held("a") { 1.0 } else { 0.0 });
    this.to = limit(this.to + way * 5.5 * seconds, -reach(), reach());
    this.x += limit(this.to - this.x, -9.0 * seconds, 9.0 * seconds);
    this.hurt = max(this.hurt - seconds, 0.0); this.boost = max(this.boost - seconds, 0.0); this.deal = max(this.deal - seconds, 0.0); this.title = max(this.title - seconds, 0.0);
    for i in 0..this.flung.len() { this.flung[i].t += seconds; }
    while this.flung.len() > 0 && this.flung[0].t > 0.6 { this.flung.remove(0); } this.cold = max(this.cold - seconds, 0.0); this.sticky = max(this.sticky - seconds, 0.0);
    this.near = max(this.near - 6.0 * seconds, 0.0); this.pops = 0;

    // The crowd walks. Quick ones and the king go no further than whoever is in front of them
    let slow = if this.sticky > 0.0 { 0.3 } else { 1.0 }; let before = -9.0;
    // Far away they run, so there's never long to wait. Three times in a stand all of them come at once
    let left = (this.queue.len() + this.ranks.len()) * 1.0 / this.all; this.surge = max(this.surge - seconds, 0.0);
    if this.waves < 3 && this.surge <= 0.0 && left < [0.75, 0.48, 0.2][this.waves] { this.waves += 1; this.surge = 4.0; shake(0.35); sound("horn"); rise(if this.waves == 3 { "Last rush!" } else { "Here they come!" }, 0.5, 0.42, 0.095, "bad"); }
    if this.ranks.len() > 0 { slow *= min(1.0 + max(this.ranks[0].at - 9.0, 0.0) * this.rush, 3.6) * if this.surge > 0.0 { 1.5 } else { 1.0 }; }
    for i in 0..this.ranks.len() {
        let kind = this.ranks[i].kind;
        let speed = switch kind { "q" => 1.6, "K" => 0.5, "C" => 0.8, "s" => 0.85, _ => 0.95 } * if is_big(kind) { 1.0 } else { this.pace };
        let at = max(this.ranks[i].at - speed * (if kind == "K" { min(slow, 1.0) } else { slow }) * seconds, before + if is_big(kind) { 1.5 } else { 0.56 });
        this.ranks[i].at = at; before = at;
        if kind == "K" { this.king_acts(seconds, this.ranks[i]); before += 1.0; } else if kind == "C" { before += 0.6; }
    }
    if this.ranks.len() > 0 && this.ranks[0].at < if is_big(this.ranks[0].kind) { 2.4 } else { 1.7 } { this.wall_breaks(); if this.phase != "run" { return true; } }
    this.fill_up(17.0);

    // Signs come down the left side once the little gate is open, and every sixth in a row brings more
    if this.latch <= 0 {
        this.next_sign -= seconds;
        if this.next_sign <= 0.0 { this.next_sign += 0.6; this.add_board(max(24.0, if this.boards.len() > 0 { this.boards[this.boards.len() - 1].at + 1.6 } else { 0.0 })); }
        for i in 0..this.boards.len() { this.boards[i].at -= 3.4 * seconds; }
    }
    if this.boards.len() > 0 && this.boards[0].at < 0.4 {
        let n = this.boards[0].n; let gold = this.boards[0].most == 0; this.boards.remove(0);
        if lane_of(this.x) != 0 { this.row = 0; }
        else if n < 0 {
            let lost = min(-n, this.goos - 1); this.goos -= lost; this.row = 0; shake(0.3); sound("bad");
            this.say_at("-" + lost, -lane_x(), 1.4, 0.0, 0.11, "bad"); this.burst_at(-lane_x(), 0.6, 0.0, "bad", 14);
        } else {
            this.row += 1; let more = if this.row % 6 == 0 && gold { n * 3 } else { n };
            this.goos += more; this.boost = max(this.boost, 0.3); sound("friend"); this.say_at("+" + more, -lane_x(), 1.4, 0.0, if more > n { 0.11 } else { 0.075 }, "gold"); this.burst_at(-lane_x(), 0.6, 0.0, "good", 8);
        }
    }

    // Throws: more of them the more you are, from side to side of your goos, and all go up the lane you're in
    this.fire -= seconds;
    if this.cold <= 0.0 {
        if this.fire <= 0.0 { this.fire = 0.24; sound("throw"); }
        let rate = this.throws(); let lane = lane_of(this.x); let wide = min(rate / 4.17 - 1.0, if lane == 1 { 4.0 } else { 2.0 }) * 0.21;
        this.load += rate * seconds;
        while this.load >= 1.0 {
            this.load -= 1.0; this.thrown += 1; let x = this.x + ((this.thrown * 0.618034) % 1.0 * 2.0 - 1.0) * max(wide, 0.0);
            if lane == 1 { x = limit(x, -1.4, 1.4); }
            this.shots.push(#{ x: x, at: 0.6 + (this.thrown % 3) * 0.3, power: this.goos * this.power * 4.17 / rate, lane: lane, from: x, aim: -1 });
        }
    }
    // A throw bends, up to two columns, away from an empty column and to whoever is far ahead of the rest
    // (It chooses once, and again only when nobody is left there)
    this.find_front(); let i = 0; let many = this.ranks.len(); let ahead = 26.0 * seconds; let aside = 16.0 * seconds; let gate = 4.6 + this.near;
    while i < this.shots.len() {
        let shot = this.shots[i]; let at = shot.at + ahead; let gone = at > 30.0;
        if shot.lane == 1 {
            let x = shot.x;
            if many > 0 {
                let c = shot.aim; if c < 0 || this.front[c] >= this.ranks.len() { c = this.aim_from(x, shot.from); this.shots[i].aim = c; }
                if c >= 0 { x += limit(cell_x(c) - x, -aside, aside); this.shots[i].x = x; }
            }
            gone = gone || this.hit_crowd(x, at, shot.power);
        } else if shot.lane == 0 { gone = gone || this.hit_boards(at); }
        else if at > gate { gone = this.hit_gate(shot.power); gate = 4.6 + this.near; }
        if gone { this.shots.remove(i); } else { this.shots[i].at = at; i += 1; }
    }
    if this.ranks.len() == 0 && this.queue.len() == 0 { this.win(); }
    true
}

// `front` is the first row with somebody in each column, a captain or the king being in all of them
fn find_front() {
    let many = this.ranks.len(); let front = [many, many, many, many, many, many, many]; let left = 7; let r = 0;
    while r < many && left > 0 {
        if is_big(this.ranks[r].kind) { for c in 0..7 { if front[c] == many { front[c] = r; } } break; }
        let cells = this.ranks[r].cells; for c in 0..7 { if front[c] == many && cells[c] > 0 { front[c] = r; left -= 1; } }
        r += 1;
    }
    this.front = front;
}
// The column a throw bends to: the closest of those within two columns, less so the farther its first goo is behind the rest.
// -1 when there's nobody, or a captain or the king, who's hit from anywhere
fn aim_from(x, from) {
    let best = -1; let least = 99.0; let many = this.ranks.len(); let first = if many > 0 { this.ranks[0].at } else { 0.0 };
    for c in 0..7 {
        let r = this.front[c]; let to = cell_x(c); if r >= many || abs(to - from) > 1.05 || is_big(this.ranks[r].kind) { continue; }
        let far = abs(to - x) + (this.ranks[r].at - first) * 0.15; if far < least { least = far; best = c; }
    }
    best
}

// How many throws a second
fn throws() { min(3.0 + 1.8 * sqrt(this.goos * 1.0), 34.0) }

fn win() {
    this.phase = "won"; this.wait = 1.3; this.from = (); this.shots = [];
    this.stars = if this.helped { 1 } else { limit(this.walls, 1, 3) };
    this.harder = 1.0; this.lost_at = 0;
    this.trek_won(this.stars); sound("win"); shake(0.3); fireworks(["goo", "gold", "good", "gold"], 0.45);
    if this.trek.level < trek_last() || this.trek.level > trek_last() { this.tell("w" + this.trek.level); } else { this.tell("end"); }
}

fn finished() { false }
fn status() { if this.phase == "run" { this.trek_name() + ". " + counted(this.goos, "goo") } else { this.trek_name() } }
fn share() {
    if this.phase != "won" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.stars { "⭐" } else { "▫️" }; }
    "Hold the Bridge, " + this.trek_name().to_lower() + "\n" + line + " with " + counted(this.goos, "goo")
}

/* ---- A demo ---- */

// Signs while nobody is close, a gate when there's time to break it, and the crowd as soon as it's near
fn demo_play(seconds) {
    this.to += limit(this.demo_way() - this.to, -5.0 * seconds, 5.0 * seconds);
}
fn demo_way() {
    if this.blow != () && this.blow.left < 1.35 {
        let here = lane_of(this.to);
        if this.blow.lanes.contains(here) || this.blow.lanes.contains(lane_of(this.x)) { for l in [1, 2, 0] { if !this.blow.lanes.contains(l) { return (l - 1) * lane_x(); } } }
        return this.to;
    }
    if this.ranks.len() == 0 { return this.to; }
    let first = this.ranks[0]; let king = first.kind == "K"; let does = this.goos * this.power * 4.1;
    let time = (min(first.at, 9.0) - 5.5 + max(first.at - 9.0, 0.0) * 0.45) / (if first.kind == "q" { 1.6 } else { 0.95 } * this.pace) / if this.surge > 0.0 { 1.5 } else { 1.0 };
    if !king {
        // Signs or a gate, whichever brings more goos a second, while there's time for it
        let g = this.gates[this.gate]; let takes = max(g.hp / does, 0.1); let bring = if "0123456789".contains(g.gift[0]) { parse_int(g.gift) * 1.0 } else { this.goos * 0.4 };
        let signs = max(this.sign, this.goos / 30) * 2.3; let left = lane_of(this.to) == 0;
        if takes < time - 1.0 && (bring / (takes + 0.6) > signs || (this.latch > 0 && time < 4.0)) && !(left && this.row > 0 && this.row < 6 && time > 2.0) { return lane_x(); }
        if time > if left { 1.5 } else { 2.6 } { return -lane_x(); }
    }
    if king || first.kind == "C" { return 0.0; }
    // The closest column that still has somebody in the first rows
    let best = 3; let least = 99.0;
    for c in 0..7 { for r in 0..min(this.ranks.len(), 6) {
        if is_big(this.ranks[r].kind) { break; }
        if this.ranks[r].cells[c] > 0 { let far = this.ranks[r].at * 1.4 + abs(cell_x(c) - this.x); if far < least { least = far; best = c; } break; }
    } }
    limit(cell_x(best), -0.84, 0.84)
}

/* ---- Drawing ---- */

fn bridge_now() { content("bridges")[this.bridge] }
fn look() { camera(this.x * 0.24, 8.3, 6.9, this.x * 0.24, 0.0, -6.6, 43); }

// A goo of the crowd, made once. `half` is which part of a row, and `on` who of it is still there
fn part_of_row(p, far) {
    let kind = p.kind; let half = p.half;
    for k in 0..if half == 0 { 4 } else { 3 } {
        if (p.on / [1, 2, 4, 8][k]) % 2 == 0 { continue; }
        let i = half * 4 + k; let x = cell_x(i); let hop = luck(i * 3 + 7) * 0.05; let turn = (luck(i + 11) - 0.5) * 16.0;
        solid_goo(#{ x: x, y: hop, z: (luck(i + 31) - 0.5) * 0.14, w: 0.47, h: 0.5, turn: turn, color: if kind == "q" { "quick" } else { "foe" }, eyes: if kind == "q" { "slits" } else { "round" }, mood: "angry", wears: if far { [] } else { switch kind { "a" => ["helmet"], "q" => ["horns"], "b" => ["beanie"], "t" => ["top_hat"], _ => [] } } });
        // (Far away a hat is one piece in place of three)
        if far { switch kind {
            "b" => solid_ball(#{ x: x, y: hop + 0.46, z: 0, w: 0.31, h: 0.27, d: 0.31, color: "#35a7e0" }),
            "a" => solid_ball(#{ x: x, y: hop + 0.44, z: 0, w: 0.4, h: 0.3, d: 0.4, color: "star" }),
            "t" => solid_can(#{ x: x, y: hop + 0.55, z: 0, w: 0.24, h: 0.24, color: "#3b3550" }),
            _ => ()
        } }
    }
}
// The halves of a row, those with a hat apart from those who lost it, and where its shields are
fn look_of_row(kind, cells) {
    let hats = kind == "b" || kind == "a" || kind == "t"; let first = if kind == "s" { "r" } else { kind }; let parts = []; let shields = [];
    for half in 0..2 {
        let on = 0; let bare = 0;
        for k in 0..if half == 0 { 4 } else { 3 } { let has = cells[half * 4 + k]; if has > 0 { if hats && has == 1 { bare += 1 << k; } else { on += 1 << k; } } }
        if on > 0 { parts.push(#{ name: "row " + first + half + "-" + on, far: "far " + first + half + "-" + on, kind: first, half: half, on: on }); }
        if bare > 0 { parts.push(#{ name: "row r" + half + "-" + bare, far: "far r" + half + "-" + bare, kind: "r", half: half, on: bare }); }
    }
    if kind == "s" { for c in 0..7 { if cells[c] > 1 { shields.push(cell_x(c)); } } }
    #{ parts: parts, shields: shields }
}

fn draw_ranks() {
    let calm = this.phase == "won";
    for r in 0..this.ranks.len() {
        let kind = this.ranks[r].kind; let at = this.ranks[r].at;
        if kind == "K" { this.draw_king(at, this.ranks[r].hp * 1.0 / this.ranks[r].most); continue; }
        if kind == "C" { this.draw_captain(at, this.ranks[r].hp * 1.0 / this.ranks[r].most, r == 0); continue; }
        // (What a row looks like is worked out when it changes, and not each time it's drawn)
        if this.ranks[r].look == () { this.ranks[r].look = look_of_row(kind, this.ranks[r].cells); }
        let look = this.ranks[r].look; let size = this.ranks[r].size; let beat = this.time * if kind == "q" { 13.0 } else { 8.0 } + at * 2.1;
        let step = [sin(beat), sin(beat + 1.1)];
        // (Tilting them too would take as long as all the rest, and nobody sees it)
        let far = at > 15.0; let up = [abs(step[0]) * 0.12, abs(step[1]) * 0.12];
        for p in look.parts { let name = if far { p.far } else { p.name }; if model(name) { part_of_row(p, far); end_model(); } solid_model(name, #{ y: up[p.half], z: -at, size: size }); }
        if look.shields.len() > 0 { make_flung(); } for x in look.shields { solid_model("flung shield", #{ x: x, y: 0.34 + abs(step[0]) * 0.1, z: -at + 0.3 }); }
    }
}

// At the end of the story the crowd sits down on the bridge
fn draw_friends() {
    for r in 0..9 {
        let name = "friends" + r % 3;
        if model(name) {
            for i in 0..7 { let k = i + r % 3 * 7; solid_goo(#{ x: cell_x(i), y: 0.0, z: (luck(k + 3) - 0.5) * 0.3, w: 0.5, h: 0.4, turn: (luck(k + 11) - 0.5) * 50.0, color: "foe", eyes: "round", mood: if k % 3 == 0 { "joy" } else { "happy" }, wears: switch k { 4 => ["scarf"], 8 | 19 => ["beanie"], 13 => ["helmet"], 16 => ["top_hat"], _ => [] } }); }
            end_model();
        }
        solid_model(name, #{ x: (luck(r + 60) - 0.5) * 0.3, y: 0.0, z: -3.2 - r * 0.95, turn: (luck(r + 70) - 0.5) * 8.0 });
    }
}

fn draw_captain(at, part, first) {
    let step = this.time * 5.0 + at; let hit = first && this.hurt > 0.06;
    solid_goo(#{ name: "captain" + (at / 4.0).to_int(), x: sin(step) * 0.08, y: abs(sin(step)) * 0.14, z: -at, w: 1.75, h: 1.7, turn: sin(step) * 5.0, color: if hit { "#ffb0a8" } else { "captain" }, eyes: "slits", mood: if part < 0.35 { "worried" } else { "angry" }, wears: ["horns"] });
}

fn draw_king(at, part) {
    let look = this.bridge_now(); let lean = 0.0; let up = 0.0;
    if this.blow != () { lean = (this.blow.lanes[0] - 1) * 0.4; up = max(0.5 - abs(this.blow.left - 0.45), 0.0) * 2.2; }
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
    let b = this.bridge; let road = "road" + b; let edge = "edge" + b; let lane = "lane" + b;
    if model("bridge " + b) {
        solid_block(#{ x: 0, y: -0.3, z: -17.0, w: 6.9, h: 0.6, d: 50.0, color: road, look: "stone" });
        for s in [-1, 1] {
            // The side lanes, a little raised, with a wall along the crowd's, and the bridge's own walls outside
            solid_block(#{ x: s * 2.42, y: 0.02, z: -23.0, w: 1.45, h: 0.08, d: 38.0, color: lane });
            solid_block(#{ x: s * 1.6, y: 0.16, z: -23.4, w: 0.2, h: 0.36, d: 38.0, color: edge, look: "stone" });
            solid_block(#{ x: s * 3.36, y: 0.2, z: -17.0, w: 0.34, h: 0.6, d: 50.0, color: edge, look: "stone" });
            for k in 0..13 { solid_block(#{ x: s * 3.36, y: 0.62, z: 6.0 - k * 3.6, w: 0.42, h: 0.42, d: 0.9, color: edge, look: "stone" }); }
            solid_can(#{ x: s * 1.6, y: 0.55, z: -4.3, w: 0.42, h: 1.2, color: edge, look: "stone" });
            solid_can(#{ x: s * 1.6, y: 1.35, z: -4.3, w: 0.46, h: 0.5, top: 0, color: "steel" });
        }
        for k in 0..4 { solid_block(#{ x: 0, y: -3.2, z: -2.0 - k * 11.0, w: 5.6, h: 5.4, d: 2.2, color: edge, look: "stone" }); }
        end_model();
    }
    solid_model("bridge " + b, #{ x: 0, y: 0, z: 0 });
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
    for n in 0..7 { for s in [-1, 1] {
        let k = n * 2 + (s + 1) / 2 + b * 40; let x = s * (7.6 + luck(k) * 4.0 + n * 0.5); let z = 3.0 - n * 7.0 - luck(k + 50) * 3.0;
        if b == 1 && k % 3 != 0 { grow_cactus(x, -2.5, z, 1.3, 2.2 + luck(k) * 1.2, "leaves1", k); }
        else if b == 3 && k % 2 == 0 { grow_glowcap(x, -2.5, z, 2.0, 2.6 + luck(k), 0.2, "#8d7fd0", "glow3", "glow"); }
        else { solid_tree(#{ x: x, y: -2.5, z: z, w: 2.6, h: 3.4 + luck(k + 9), color: "leaves" + b, trunk: "trunk", seed: k, kind: if b == 2 { "pine" } else { "leafy" } }); }
    } }
}

// A sign on the left: a panel on two feet, with how many it brings
fn draw_signs() {
    for i in 0..this.boards.len() {
        let b = this.boards[i]; let color = this.board_color(i);
        if model("sign " + color) {
            solid_block(#{ x: 0, y: 0.72, z: 0, w: 1.16, h: 0.86, d: 0.07, round: 0.03, color: fade(color, 0.72), look: "jelly" });
            solid_block(#{ x: 0, y: 1.17, z: 0, w: 1.22, h: 0.07, d: 0.1, round: 0.03, color: color, look: "glow" });
            for s in [-1, 1] { solid_can(#{ x: s * 0.6, y: 0.6, z: 0, w: 0.11, h: 1.2, color: color }); }
            end_model();
        }
        solid_model("sign " + color, #{ x: -2.42, y: 0, z: -b.at });
    }
    if this.latch > 0 { steel_gate(-2.42, 4.6, 0.8, this.latch * 1.0 / this.most_latch); }
}
fn is_gold(i) { this.latch <= 0 && lane_of(this.x) == 0 && this.boards[i].n > 0 && this.boards[i].most == 0 && (this.row + 1 + i) % 6 == 0 }
fn board_color(i) { if this.boards[i].n < 0 { "bad" } else if this.is_gold(i) { "gold" } else if this.boards[i].most > 0 { "mended" } else { "good" } }

// A steel gate with striped edges, which glows and leans the closer it is to breaking
fn steel_gate(x, at, high, part) {
    if part >= 1.0 { let name = "steel " + high; if model(name) { steel_parts(0.0, 0.0, high, 1.0); end_model(); } solid_model(name, #{ x: x, y: 0, z: -at }); return; }
    steel_parts(x, at, high, part);
}
fn steel_parts(x, at, high, part) {
    let hot = 1.0 - part; let lean = hot * -16.0;
    solid_block(#{ x: x, y: high / 2.0 + 0.04, z: -at, w: 1.36, h: high, d: 0.2, round: 0.04, tilt: lean, color: mix(paint("door"), "#ff5a1f", hot * hot * 0.85) });
    for k in 0..6 { for e in [0.06, 0.94] { solid_block(#{ x: x - 0.56 + k * 0.224, y: high * e + 0.04, z: -at + 0.03 + hot * (e - 0.5) * -0.28 * high, w: 0.225, h: 0.12, d: 0.22, tilt: lean, color: if k % 2 == 0 { "star" } else { "#2a2536" } }); } }
    for s in [-1, 1] { solid_can(#{ x: x + s * 0.72, y: high * 0.55, z: -at, w: 0.2, h: high * 1.12, color: "steel" }); }
}

fn gate_at(i) { 5.0 + (i - this.gate) * 3.4 + this.near }
fn draw_gates() {
    for i in this.gate..min(this.gate + 7, this.gates.len()) {
        let at = this.gate_at(i); let g = this.gates[i]; let part = g.hp * 1.0 / g.most;
        // What it holds stands behind it, high enough to see over the gate
        let color = switch g.gift { "double" => "double", "big" | "sticky" | "boom" | "wall" => "odd", _ => "gold" };
        if model("gift " + color) {
            solid_block(#{ x: 0, y: 1.6, z: 0, w: 1.3, h: 0.95, d: 0.08, round: 0.03, color: fade(color, 0.8), look: "jelly" });
            solid_block(#{ x: 0, y: 2.1, z: 0, w: 1.36, h: 0.08, d: 0.11, round: 0.03, color: color, look: "glow" });
            for s in [-1, 1] { solid_can(#{ x: s * 0.67, y: 1.05, z: 0, w: 0.12, h: 2.1, color: color }); }
            end_model();
        }
        solid_model("gift " + color, #{ x: 2.42, y: 0, z: -at - 0.8 });
        steel_gate(2.42, at, 1.0, part);
    }
}

// The walls you stand behind: this one, and those left to fall back to
fn draw_walls() {
    for n in 0..min(this.walls, 3) {
        let z = -1.25 + n * 3.1;
        for i in 0..5 { solid_block(#{ x: (i - 2) * 0.62, y: 0.2, z: z, w: 0.56, h: 0.46 + (i % 2) * 0.1, d: 0.26, round: 0.07, color: "wall", look: "stone", seed: i + n * 7 }); }
    }
    if this.sticky > 0.0 { solid_can(#{ x: 0, y: 0.05, z: -6.5, w: 2.9, h: 0.06, d: 9.0, color: fade("slime", limit(this.sticky, 0.0, 1.0) * 0.8), look: "jelly" }); }
}

// Your goos stand close together, up to forty of them. All look the same from behind, so each is one of a few models
fn draw_squad() {
    let many = min(this.goos, 40); let won = this.phase == "won"; let mood = if won { "joy" } else if this.cold > 0.0 { "worried" } else if this.phase == "lost" { "dizzy" } else { "happy" };
    let color = if this.cold > 0.0 { "ice" } else { "goo" };
    for again in 0..2 { for lead in 0..2 {
        if model("mine " + mood + lead) { solid_goo(#{ x: 0, y: 0, z: 0, w: 0.54, h: 0.54, color: color, mood: mood, wears: if lead == 1 { ["scarf"] } else { [] } }); end_model(); }
    } }
    let close = if many < 8 { 0.31 } else { 0.31 - min(many - 8, 32) * 0.0018 }; let kick = max(this.fire - 0.12, 0.0) * 0.9;
    for i in 0..many {
        let a = i * 2.39996; let r = close * sqrt(i * 1.0); let x = limit(this.x + sin(a) * r, -3.05, 3.05);
        let hop = if won { abs(sin(this.time * 7.0 + i)) * 0.4 } else { abs(sin(this.time * 6.5 + i * 1.9)) * 0.1 };
        let turn = if won { 0.0 } else { 180.0 * (1.0 - limit(sin(this.time * 0.8 + i * 2.4) * 7.0 - 6.0, 0.0, 0.75)) };
        solid_model("mine " + mood + if i == 0 { 1 } else { 0 }, #{ x: x, y: hop, z: 0.3 + cos(a) * r + if won { 0.0 } else { kick }, turn: turn });
    }
    // A ring of light when more join
    if this.boost > 0.0 { let w = close * sqrt(many * 1.0) * 2.0 + 1.6 - this.boost; solid_can(#{ x: this.x, y: 0.035, z: 0.3, w: w, h: 0.04, d: w, color: fade("star", min(this.boost * 1.6, 0.75)), look: "glow" }); }
    // Throws are streaks of light, and every one of them is a throw that hits
    let size = 0.12 + min(this.power, 5) * 0.03;
    for s in this.shots { solid_ball(#{ x: s.x, y: 0.42, z: -s.at, w: size, h: size, d: 0.7 + size, color: if this.power > 2 { "hot" } else { "throw" }, look: "glow" }); }
}
// Whatever flies off, made once. (The engine forgets every model when it has too many, which may be while these are made, so it
// goes over them twice)
fn make_flung() { for again in 0..2 { make_flung_once(); } }
fn make_flung_once() {
    if model("flung goo") { solid_goo(#{ x: 0, y: -0.25, z: 0, w: 0.47, h: 0.5, color: "popped", eyes: "round", mood: "dizzy" }); end_model(); }
    if model("flung b") { solid_ball(#{ x: 0, y: 0, z: 0, w: 0.4, h: 0.3, d: 0.4, color: "good" }); solid_ball(#{ x: 0, y: 0.18, z: 0, size: 0.14, color: "light" }); end_model(); }
    if model("flung a") { solid_ball(#{ x: 0, y: 0, z: 0, w: 0.44, h: 0.32, d: 0.44, color: "gold" }); solid_can(#{ x: 0, y: -0.08, z: 0, w: 0.52, h: 0.05, color: "gold" }); end_model(); }
    if model("flung t") { solid_can(#{ x: 0, y: 0.1, z: 0, w: 0.28, h: 0.34, color: "#2a2536" }); solid_can(#{ x: 0, y: -0.08, z: 0, w: 0.5, h: 0.05, color: "#2a2536" }); end_model(); }
    if model("flung shield") { solid_can(#{ x: 0, y: 0, z: 0, w: 0.46, h: 0.07, tilt: 90, color: "steel" }); solid_ball(#{ x: 0, y: 0, z: 0.05, size: 0.15, color: "gold" }); end_model(); }
}
// Those that were hit, flying off
fn draw_flung() {
    if this.flung.len() == 0 { return; }
    make_flung();
    for f in this.flung { let t = f.t; solid_model("flung " + f.what, #{ x: f.x + f.way * t, y: 0.5 + t * 5.2 - t * t * 8.0, z: -f.at - t * 2.5, roll: t * 700.0 * if f.way > 0.0 { -1.0 } else { 1.0 }, size: 1.0 - t * 0.9 }); }
}

fn words_at(words, x, y, at, size, most, color) {
    let spot = on_screen(x, y, -at); if spot == () || spot.y > view_height() + 0.1 { return; }
    let s = min(size / spot.far, most); text(words, spot.x + s * 0.03, spot.y + s * 0.05, s, "#1b1236a0"); text(words, spot.x, spot.y, s, color);
}

fn draw_words() {
    let i = this.boards.len() - 1;
    while i >= 0 { let b = this.boards[i]; if b.at < 17.0 { words_at((if b.n > 0 { "+" } else { "" }) + if this.is_gold(i) { b.n * 3 } else { b.n }, -2.42, 0.74, b.at - 0.08, if abs(b.n) > 9 { 0.8 } else { 0.95 }, 0.12, "light"); } i -= 1; }
    if this.latch > 0 { words_at("" + this.latch, -2.42, 0.46, 4.42, 0.9, 0.12, "light"); }
    let n = min(this.gate + 5, this.gates.len()) - 1;
    while n >= this.gate {
        let g = this.gates[n]; let at = this.gate_at(n); let word = switch g.gift { "big" => "Big", "sticky" => "Slow", "boom" => "Boom", "wall" => "Wall", "double" => "x2", _ => "+" + g.gift };
        words_at(word, 2.42, 1.62, at + 0.72, if word.len() > 3 { 0.68 } else { 0.92 }, 0.1, "light");
        if n == this.gate { words_at("" + max(g.hp, 0.0).ceiling().to_int(), 2.42, 0.56, at - 0.18, if g.hp > 9999.0 { 0.62 } else if g.hp > 999.0 { 0.78 } else { 0.95 }, 0.11, "light"); }
        n -= 1;
    }
    // What a captain or the king still takes. It's farther up for those farther away, who are drawn first
    let r = this.ranks.len() - 1;
    while r >= 0 {
        let one = this.ranks[r]; r -= 1; if !is_big(one.kind) { continue; }
        let king = one.kind == "K"; let spot = on_screen(0, if king { 3.1 } else { 2.35 }, -one.at); if spot == () { continue; }
        let w = limit(if king { 4.0 } else { 2.6 } / spot.far, 0.13, 0.4); let size = limit(w * 0.26, 0.036, 0.075); let y = max(spot.y - 0.05, 0.225);
        rect(spot.x - w / 2.0 - 0.006, y - 0.006, w + 0.012, 0.042, 0.02, "#1b1236"); bar(one.hp / one.most, spot.x - w / 2.0, y, w, 0.03, "bad");
        let left = "" + max(one.hp, 0.0).ceiling().to_int(); text(left, spot.x + 0.003, y - size * 0.55 + 0.004, size, "#1b1236"); text(left, spot.x, y - size * 0.55, size, "light");
    }
    // How many you are
    let spot = on_screen(this.x, 0.0, 1.75); let words = "" + this.goos;
    if spot != () { let w = 0.07 + words.len() * 0.032; rect(spot.x - w / 2.0, spot.y - 0.036, w, 0.072, 0.036, "button"); text(words, spot.x, spot.y + 0.002, 0.056, "light"); }
}

fn draw_top() {
    draw_map_button(map_button());
    rect(0.03, 0.022, 0.8, 0.11, 0.05, paint("shade"));
    text(this.trek_name(), 0.2, 0.056, fits(this.trek_name(), 0.3, 0.042), paint("light"));
    // How much of the crowd is still to come
    let left = this.queue.len() + this.ranks.len(); bar(1.0 - left * 1.0 / this.all, 0.06, 0.085, 0.46, 0.028, paint("star"));
    for i in 0..3 { sign("shield", 0.58 + i * 0.078, 0.042, 0.066, 0.07, if i < this.walls { "wall_on" } else { fade("light", 0.2) }); }
}

fn draw() {
    this.catch_up();
    this.look(); let b = this.bridge;
    sky("sky" + b, "haze" + b); haze("haze" + b, 30.0, 62.0);
    this.draw_land(); this.draw_bridge(); this.draw_walls(); this.draw_signs(); this.draw_gates(); this.draw_ranks(); this.draw_blow(); this.draw_flung(); if this.phase == "won" && this.trek.level == trek_last() { this.draw_friends(); } this.draw_squad();
    if this.on_map() { this.draw_trek(); return; }
    this.draw_words(); this.draw_top();
    if this.talking() { this.draw_talk(); return; }
    if this.phase == "run" {
        // The edges glow red while somebody is close to the wall
        if this.ranks.len() > 0 && this.ranks[0].at < 5.5 { let red = (5.5 - this.ranks[0].at) / 3.8 * (0.75 + sin(this.time * 9.0) * 0.25); for k in 1..11 { for left in [0.0, 1.0 - 0.009 * k] { rect(left, -1.0, 0.009 * k, view_height() + 2.0, 0.0, fade("bad", limit(red * 0.085, 0.0, 0.085))); } } }
        if this.trek.level < 4 && this.ranks.len() > 0 && this.ranks[0].at > 12.0 && this.queue.len() + this.ranks.len() == this.all { hint(["Slide left for more goos", "Slide right to break a gate", "Middle: hold them back"][this.trek.level - 1], 0.18); }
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
        this.draw_trek_end(#{ title: if this.trek.level % 6 == 0 && this.trek.level <= trek_last() { "The bridge is safe!" } else { "You held it!" }, good: true, stars: this.stars, goo: "goo", says: if this.stars == 3 { "Every wall still stands. " + goos + "!" } else if this.helped { "Hold on without help for more stars" } else { "Keep all three walls for three stars" } });
    } else { draw_card(#{ title: "The walls are down", good: false, goo: "goo", says: "Friends are coming to help. Go on from right here" }, lost_buttons()); }
}
