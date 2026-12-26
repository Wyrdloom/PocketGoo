// Goo Quest. Six lands to walk through, each with its battles in turns, then a tower that never ends.
//
// `mode` is the screen: walk, battle, heal (the color comes home), menu (the backpack), stall, tower, or card.
// A land is rows of letters in `map0` to `map5`, x across and z down, a square for each: `#` what can't be passed, `~` water,
// `,` path, `=` a bridge, `HHH` over `HHH` a house, `TT` over `TT` what stands in the square, `S` the start, `F` a campfire,
// `C` a chest, `*` buttons, `i` what somebody lost, `u` where nobody seems to be, `n` a sign, `a` to `d` people, `1` to `5` foes,
// `B` the boss, `G` a gate that opens for a friend. In the place with a trick: `p` a stone that swaps the hedges `A` and `V`,
// `o` a boulder and `_` a hole, `'` slippery, `s` the light, `/` and `\` mirrors, `x` a crystal and `g` its gate, `D` doors,
// `l` and `L` lamps, and `:` a floor that's only there in the light (`;`). In `rows`, `P` is somebody and `O` an open chest.
//
// Battles hold no luck but whom a foe picks, which is shown first. `foresee` plays the foes' turn on a copy, with the very
// function that plays it for real, so the numbers shown are always true.

fn theme() { #{ button_ink: "light" } }
fn index_in(list, one) { for i in 0..list.len() { if list[i] == one { return i; } } -1 }

fn start(puzzle) {
    let game = #{
        mode: "walk", land: 0, reached: 0, step: [0, 0, 0, 0, 0, 0], healed: [false, false, false, false, false, false], took: [], lit: [], rows: [], x: 0.0, z: 0.0, way: [0.0, -1.0], moving: false, trail: [], time: 0.0,
        folk: [], posts: [], flip: false, slide: (), shove: 0.0, rolled: (), beam: [], hand: false, swap: 0.0, near: (), goal: (), hints: [], think: 0.0, still: 1.5, last_fire: "", after: "",
        friends: ["you"], crew: ["you"], knows: #{ you: ["bubble", "listen"] }, set: #{ you: ["bubble", "listen"] }, wear: #{ you: "" }, charms: [], jelly: 0, coins: 0, book: #{}, ease: #{}, nobody: 0,
        b: (), looking: false, quick: false, instant: false, open: "you", tab: "goos", heal: 0.0, floor: 1, most_floor: 0, last_fight: (), falls: 0, tapped: (),
        talk: [], said: 0, quiet: 0.0, told: [], note: "", note_time: 0.0, stick: (), pull: [0.0, 0.0]
    };
    game.enter_land(0);
    game.tell("in");
    game
}

fn healed_count() { let n = 0; for h in this.healed { if h { n += 1; } } n }
// How strong everybody is, from the colors that came home. Nothing else makes goos stronger but what they wear and jelly.
fn might() { let n = this.healed_count(); 1 + (if n >= 2 { 1 } else { 0 }) + if n >= 4 { 1 } else { 0 } }
fn charm_of(k) { let c = this.wear[k] ?? ""; if c == "" { #{} } else { content("charm " + c) } }
fn hearts_of(k) { content("goo " + k).hp + this.jelly + this.healed_count() * 2 + (this.charm_of(k).hp ?? 0) }

// (In a demo nobody watching is "You")
fn goo_name(k) { if k == "you" && demo() { "Blue" } else { content("goo " + k).name } }

/* ---- The tale: each land's lines are a list of their own ---- */

fn tell(part) {
    let key = part + this.land;
    let lines = content("tale" + this.land)[part];
    if part == "tower" || part == "gate" || part.starts_with("down") { key = part; lines = content("tale")[part]; }
    if lines == () || this.told.contains(key) { return; }
    this.told.push(key);
    this.say_lines(lines);
}
fn say_again(part) { let lines = content("tale" + this.land)[part]; if lines != () { this.say_lines(lines); } }
fn say_lines(lines) { this.talk = lines; this.said = 0; line_begins(); this.stick_up(); this.moving = false; }
fn hush() {
    this.talk = []; this.said = 0; this.still = 0.6;
    let next = this.after;
    this.after = "";
    switch next {
        "fight b" => this.meet_foes("b"),
        "fight B" => this.meet_foes("B"),
        "heal" => { this.mode = "heal"; this.heal = 0.0; sound("bell"); }
        "home" => { this.mode = "card"; if this.land == 5 { this.told.push("done"); } }
        _ => {}
    }
}

/* ---- Lands ---- */

fn here(id) { this.land + " " + id }
fn has_taken(id) { this.took.contains(this.here(id)) }
fn take(id) { this.took.push(this.here(id)); }
fn trick_top() { [7, 7, 7, 7, 7, 7][this.land] }
fn in_trick() { let r = this.z.floor().to_int(); r >= this.trick_top() && r < this.trick_top() + 13 }

fn enter_land(n) {
    this.land = n; this.folk = []; this.posts = []; this.trail = []; this.slide = (); this.hand = false; this.flip = false; this.beam = []; this.goal = (); this.hints = []; this.think = 0.0; this.rolled = (); this.near = (); this.still = 1.5;
    let rows = content("map" + n).rows;
    let free = this.healed[n];
    let who = content("folk")[n];
    this.rows = [];
    for z in 0..rows.len() {
        let line = [];
        for x in 0..rows[z].len() {
            let c = rows[z].sub_string(x, 1);
            switch c {
                "S" => { this.x = x + 0.5; this.z = z + 0.5; c = ","; }
                "a" | "c" | "d" | "n" | "u" | "b" | "B" => {
                    let gone = switch c { "b" => this.step[n] >= 2, "B" => free, "u" => this.has_taken("u"), _ => false };
                    if !gone { this.folk.push(#{ l: c, k: switch c { "a" => who[0], "c" => who[1], "d" => who[2], "b" => who[3], "B" => who[4], "n" => "sign", _ => "um" }, x: x + 0.5, z: z + 0.5 }); }
                    c = if gone { "." } else { "P" };
                }
                "1" | "2" | "3" | "4" | "5" => { if !this.has_taken(c) { this.posts.push(#{ id: c, x: x + 0.5, z: z + 0.5, hx: x + 0.5, hz: z + 0.5, seen: false, tired: 0.0, turn: 0.0 }); } c = "."; }
                "C" => if this.has_taken("C" + z + "," + x) { c = "O"; }
                "*" => if this.has_taken("*" + z + "," + x) { c = "."; }
                "i" => if this.has_taken("i") { c = "."; }
                "G" => if free || this.step[n] >= 2 { c = "."; }
                "g" | "A" | "V" | "_" => if free { c = "."; }
                "l" => if free { c = "L"; }
                _ => {}
            }
            line.push(c);
        }
        this.rows.push(line);
    }
    this.light_floor();
    this.shine();
    this.find_goal();
}

fn at(x, z) { let r = (z * 1.0).floor().to_int(); let c = (x * 1.0).floor().to_int(); if r < 0 || c < 0 || r >= this.rows.len() || c > 20 { "#" } else { this.rows[r][c] } }
fn stops(c, flip) {
    switch c { "." | "," | "=" | "f" | "*" | "i" | "p" | "'" | ";" | "D" => false, "A" => !flip, "V" => flip, _ => true }
}
fn is_open(x, z, half) { !stops(this.at(x - half, z - half), this.flip) && !stops(this.at(x + half, z - half), this.flip) && !stops(this.at(x - half, z + half), this.flip) && !stops(this.at(x + half, z + half), this.flip) }

// Puts you back at a campfire, beside it
fn wake_at(land, fire) {
    if land != this.land || this.rows.len() == 0 { this.enter_land(land); }
    this.trail = []; this.slide = (); this.moving = false; this.still = 1.5; this.mode = "walk"; this.stick_up();
    for z in 0..this.rows.len() { for x in 0..21 { if this.rows[z][x] == "F" && (fire == "" || fire == "" + z) {
        for at in [[0, 1], [1, 0], [-1, 0], [0, -1]] { if !stops(this.rows[z + at[1]][x + at[0]], this.flip) { this.x = x + at[0] + 0.5; this.z = z + at[1] + 0.5; this.way = [0.0, 1.0]; break; } }
    } } }
    for i in 0..this.posts.len() { this.posts[i].x = this.posts[i].hx; this.posts[i].z = this.posts[i].hz; this.posts[i].seen = false; this.posts[i].tired = 0.0; }
    this.find_goal();
}
// Which campfires were lit in a land, by their rows, from the town up
fn fires_of(land) { let all = []; for f in this.lit { if f.starts_with(land + " ") { all.push(f.sub_string(2)); } } all }

/* ---- Where to go next ---- */

fn find_goal() {
    let n = this.land;
    let s = this.step[n];
    let l = content("lands")[n];
    this.goal = ();
    if this.healed[n] { return; }
    let spot = |list, letter| { for f in list { if f.l == letter { return f; } } () };
    let f = switch s { 0 => spot.call(this.folk, "a"), 1 => spot.call(this.folk, "b"), 3 => spot.call(this.folk, "B"), _ => () };
    if f != () { this.goal = #{ x: f.x, z: f.z, says: if s == 1 { "Find " + (if n == 5 { "who's following you" } else { content("people")[f.k].who }) } else { "Talk to " + content("people")[f.k].who } }; }
    if s == 2 { for z in 0..this.trick_top() { for x in 0..21 { if this.rows[z][x] == "F" { this.goal = #{ x: x + 0.5, z: z + 0.5, says: if this.z < this.trick_top() { "Rest by the campfire" } else { "Through " + l.place.replace_the() } }; } } } }
}
fn replace_the() { if this.starts_with("The ") { "the " + this.sub_string(4) } else { this } }

// The way there, a few steps ahead, around what's in the way
fn find_hints() {
    this.hints = [];
    if this.goal == () || this.in_trick() { return; }
    let rows = [];
    let top = this.trick_top();
    let to = [this.goal.z.floor().to_int(), this.goal.x.floor().to_int()];
    // (The trick is for finding out, so from below it the way only goes up to it)
    if this.z > top + 13.0 && this.goal.z < top + 13.0 { to = [top + 13, 10]; }
    for line in this.rows { let row = ""; for c in line { row += if stops(c, this.flip) { "#" } else { "." }; } rows.push(row); }
    let way = route(rows, [this.z.floor().to_int(), this.x.floor().to_int()], to);
    for i in 2..7 { if i < way.len() - 1 { this.hints.push([way[i][1] + 0.5, way[i][0] + 0.5]); } }
}

/* ---- Walking ---- */

fn on_press(x, y) {
    if this.mode == "heal" { if this.heal > 1.2 { this.end_heal(); } return true; }
    if this.mode == "battle" { return this.tap_in_time(); }
    if this.mode != "walk" { return false; }
    this.stick_down(x, y);
    true
}
fn on_move(x, y) { if this.mode != "walk" || this.talking() { return false; } this.stick_move(x, y); true }
fn on_release(x, y) { this.stick_up(); true }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.mode == "heal" { if key == " " || key == "Enter" || key == "Escape" { this.end_heal(); return true; } return false; }
    if this.mode == "battle" { return this.battle_key(key); }
    if this.mode == "walk" {
        if (key == " " || key == "Enter") && this.near != () { this.use_near(); return true; }
        if key == "b" { this.open_menu(); return true; }
        return is_steering(key);
    }
    if key == "Backspace" || key == "Escape" || key == "b" { this.leave_screen(); return true; }
    if key == "e" && this.mode == "menu" { this.next_open(); return true; }
    false
}
fn leave_screen() { if this.mode == "card" || this.mode == "down" { return; } this.mode = if this.mode == "menu" && this.b != () { "tower" } else { "walk" }; if this.mode == "tower" { this.b = (); } this.still = 0.6; sound("tap"); }
fn open_menu() { this.mode = "menu"; this.tab = "goos"; this.stick_up(); sound("tap"); }

fn on_frame(seconds) {
    seconds = min(seconds, 0.05);
    this.time += seconds;
    this.note_frame(seconds);
    this.feel();
    if this.talk_frame(seconds) { return true; }
    switch this.mode {
        "walk" => this.walk_frame(seconds),
        "battle" => this.battle_frame(seconds),
        "heal" => { this.heal += seconds; if this.heal > 8.0 { this.end_heal(); } }
        _ => {}
    }
    true
}

// What the song follows: drums for a battle, more of them once somebody is low on hearts, and all of it for a boss
fn feel() {
    let hot = 0.0; let boss = false;
    if this.mode == "battle" && this.b.phase != "won" && this.b.phase != "lost" {
        boss = this.b.boss;
        hot = if boss { 1.0 } else { 0.65 };
        for c in this.b.crew { if c.hp > 0 && c.hp * 3 < c.most { hot = max(hot, 0.85); } }
    }
    music("intensity", hot);
    music("boss", if boss { 1.0 } else { 0.0 });
}

fn walk_frame(seconds) {
    this.swap = max(this.swap - seconds, 0.0);
    this.still = max(this.still - seconds, 0.0);
    this.moving = false;
    if demo() { this.demo_walk(); }
    if this.slide != () { this.slide_on(seconds); }
    else {
        // Something came up beside you, such as a hedge: back to the middle of your own square, so nobody is caught in it
        if !this.is_open(this.x, this.z, 0.29) {
            let mx = this.x.floor() + 0.5 - this.x; let mz = this.z.floor() + 0.5 - this.z;
            this.x += limit(mx, -seconds * 5.0, seconds * 5.0); this.z += limit(mz, -seconds * 5.0, seconds * 5.0);
        }
        let push = this.steer();
        let much = distance(0, 0, push[0], push[1]);
        if much > 0.08 {
            this.moving = true;
            this.way = [push[0] / much, push[1] / much];
            let pace = setting("pace") * min(much * 1.15, 1.0) / much * seconds;
            let mx = push[0] * pace;
            let mz = push[1] * pace;
            let was = [this.x, this.z];
            if this.is_open(this.x + mx, this.z, 0.29) { this.x += mx; }
            if this.is_open(this.x, this.z + mz, 0.29) { this.z += mz; }
            if distance(was[0], was[1], this.x, this.z) < pace * 0.4 { this.slip_by(seconds, push); this.push_on(seconds); } else { this.shove = 0.0; }
            this.step_on(was);
        }
    }
    this.follow();
    this.touch();
    if this.talking() || this.mode != "walk" { return; }
    this.move_posts(seconds);
    if this.mode != "walk" { return; }
    this.near = this.look_near();
    this.think -= seconds;
    if this.think <= 0.0 { this.think = 0.4; this.find_hints(); }
}

// A corner that's only just in the way is slipped past, so nobody catches on trees or in narrow gaps
fn slip_by(seconds, push) {
    let along = abs(push[0]) > abs(push[1]);
    let dx = if along { if push[0] > 0.0 { 1.0 } else { -1.0 } } else { 0.0 };
    let dz = if along { 0.0 } else if push[1] > 0.0 { 1.0 } else { -1.0 };
    if stops(this.at(this.x + dx * 0.8, this.z + dz * 0.8), this.flip) { return; }
    let step = seconds * 3.0;
    if along { let off = this.z.floor() + 0.5 - this.z; if this.is_open(this.x, this.z + limit(off, -step, step), 0.29) { this.z += limit(off, -step, step); } }
    else { let off = this.x.floor() + 0.5 - this.x; if this.is_open(this.x + limit(off, -step, step), this.z, 0.29) { this.x += limit(off, -step, step); } }
}

// Friends walk where you walked
fn follow() {
    let last = if this.trail.len() > 0 { this.trail[0] } else { () };
    if last == () || distance(last[0], last[1], this.x, this.z) > 0.22 { this.trail.insert(0, [this.x, this.z]); if this.trail.len() > 26 { this.trail.pop(); } }
}

fn main_way() { if abs(this.way[0]) > abs(this.way[1]) { [if this.way[0] > 0.0 { 1 } else { -1 }, 0] } else { [0, if this.way[1] > 0.0 { 1 } else { -1 }] } }

// What happens on the square just stepped onto
fn step_on(was) {
    let r = this.z.floor().to_int();
    let c = this.x.floor().to_int();
    if was[0].floor().to_int() == c && was[1].floor().to_int() == r && this.at(this.x, this.z) != "'" { return; }
    switch this.rows[r][c] {
        "p" => { this.flip = !this.flip; sound("bell"); shake(0.12); }
        "'" => {
            let d = this.main_way();
            let x = c; let z = r;
            let from_dry = was[0].floor().to_int() != c || was[1].floor().to_int() != r;
            if from_dry { d = [c - was[0].floor().to_int(), r - was[1].floor().to_int()]; if d[0] != 0 && d[1] != 0 { d = this.main_way(); } }
            while this.at(x, z) == "'" && !stops(this.at(x + d[0], z + d[1]), this.flip) { x += d[0]; z += d[1]; }
            if x != c || z != r || from_dry { this.slide = [x + 0.5, z + 0.5]; this.way = [d[0] * 1.0, d[1] * 1.0]; sound("push"); }
        }
        _ => {}
    }
}
fn slide_on(seconds) {
    let dx = this.slide[0] - this.x;
    let dz = this.slide[1] - this.z;
    let far = distance(0, 0, dx, dz);
    let step = seconds * 8.0;
    if far <= step { this.x = this.slide[0]; this.z = this.slide[1]; this.slide = (); }
    else { this.x += dx / far * step; this.z += dz / far * step; }
}

// Leaning on a boulder for a moment rolls it on by a square
fn push_on(seconds) {
    let d = this.main_way();
    let c = this.x.floor().to_int() + d[0];
    let r = this.z.floor().to_int() + d[1];
    if this.at(c, r) != "o" { this.shove = 0.0; return; }
    this.shove += seconds;
    if this.shove < 0.16 { return; }
    this.shove = 0.0;
    let to = this.at(c + d[0], r + d[1]);
    if to == "." { this.rows[r + d[1]][c + d[0]] = "o"; this.rows[r][c] = "."; sound("push"); }
    else if to == "_" { this.rows[r + d[1]][c + d[0]] = "."; this.rows[r][c] = "."; sound("boom"); shake(0.25); this.took.push("hole " + (r + d[1]) + " " + (c + d[0])); }
    else { return; }
    this.rolled = [c + d[0], r + d[1], d[0], d[1], this.time];
}
fn put_back() {
    let map = content("map" + this.land);
    for z in this.trick_top()..this.trick_top() + 13 { for x in 0..21 { let c = map.rows[z].sub_string(x, 1); this.rows[z][x] = if c == "C" && this.has_taken("C" + z + "," + x) { "O" } else { c }; } }
    this.took = this.took.filter(|t| !t.starts_with("hole"));
    this.x = 10.5; this.z = this.trick_top() + 12.5; this.trail = []; this.slide = (); this.flip = false; this.hand = false; this.still = 1.0;
    this.light_floor(); this.shine();
    sound("bell");
}

// Which squares of the dark floor are there, now that the lamps are as they are
fn light_floor() {
    let lamps = [];
    for z in 0..this.rows.len() { for x in 0..21 { if this.rows[z][x] == "L" { lamps.push([x, z]); } } }
    if lamps.len() == 0 && this.land != 5 { return; }
    for z in 0..this.rows.len() { for x in 0..21 {
        let c = this.rows[z][x];
        if c != ":" && c != ";" { continue; }
        c = ":";
        for l in lamps { if (l[0] - x) * (l[0] - x) + (l[1] - z) * (l[1] - z) <= 13 { c = ";"; break; } }
        this.rows[z][x] = c;
    } }
}

// Where the light goes, from mirror to mirror. On the crystal, it opens the gate for good.
fn shine() {
    this.beam = [];
    if this.land != 3 { return; }
    let x = 0; let z = 0;
    for r in 0..this.rows.len() { let c = index_in(this.rows[r], "s"); if c >= 0 { x = c; z = r; } }
    let d = [1, 0];
    this.beam.push([x, z]);
    for i in 0..90 {
        x += d[0]; z += d[1];
        let c = this.at(x, z);
        if c == "/" || c == "\\" { this.beam.push([x, z]); d = if c == "/" { [-d[1], -d[0]] } else { [d[1], d[0]] }; continue; }
        if stops(c, false) {
            this.beam.push([x, z]);
            if c == "x" { for r in 0..this.rows.len() { let g = index_in(this.rows[r], "g"); if g >= 0 { this.rows[r][g] = "."; sound("find"); this.say_so("The gate is open!"); } } }
            return;
        }
    }
}

// Things that are taken or happen just by coming near
fn touch() {
    let r = this.z.floor().to_int();
    let c = this.x.floor().to_int();
    let on = this.rows[r][c];
    if on == "*" { this.rows[r][c] = "."; this.take("*" + r + "," + c); this.coins += 5; sound("find"); this.look(); rise_at("+5 buttons", this.x, 1.0, this.z, 0.055, "gold"); }
    if on == "i" { this.rows[r][c] = "."; this.take("i"); sound("find"); this.say_so("Somebody in town has lost this!"); }
    if on == "D" && this.slide == () {
        for d in content("map" + this.land).doors {
            let to = if d[0] == c && d[1] == r { [d[2], d[3]] } else if d[2] == c && d[3] == r { [d[0], d[1]] } else { continue };
            this.x = to[0] + 0.5; this.z = to[1] + 1.5; this.way = [0.0, 1.0]; this.trail = []; this.swap = 0.35; sound("pop");
            // (The finger has to come up, or go another way, before the next door)
            this.stick_up();
            return;
        }
    }
    for at in [[0.0, -0.7], [0.0, 0.7], [-0.7, 0.0], [0.7, 0.0]] {
        let x = this.x + at[0];
        let z = this.z + at[1];
        let c = this.at(x, z);
        if c == "C" { this.open_chest(x.floor().to_int(), z.floor().to_int()); return; }
        if c == "G" {
            if this.step[this.land] >= 2 { this.rows[z.floor().to_int()][x.floor().to_int()] = "."; sound("boom"); this.tell("trick"); return; }
            this.tell("gate");
        }
    }
    if this.step[this.land] == 2 && this.in_trick() { this.tell("trick"); }
}

fn open_chest(x, z) {
    this.rows[z][x] = "O";
    this.take("C" + z + "," + x);
    // (Which gift it is goes by its place from the top of the land)
    let n = 0;
    let rows = content("map" + this.land).rows;
    for r in 0..z + 1 { for c in 0..21 { if rows[r].sub_string(c, 1) == "C" && (r < z || c < x) { n += 1; } } }
    this.look();
    let p = on_screen(x + 0.5, 0.6, z + 0.5);
    if p != () { burst(p.x, p.y, "gold", 18); }
    sound("find");
    this.gain(content("gifts")[this.land][n]);
}

// A present: jelly, buttons, a skill for somebody, or something to wear
fn gain(gift) {
    let p = gift.split(" ");
    switch p[0] {
        "jelly" => { this.jelly += 1; this.say_so("Heart jelly! One more heart for everybody."); }
        "coins" => { let n = parse_int(p[1]); this.coins += n; this.say_so(counted(n, "button") + "!"); }
        "page" => { this.learn(p[1], p[2]); this.say_so("New skill for " + goo_name(p[1]) + ": " + content("skill " + p[2]).name); }
        _ => { this.charms.push(p[1]); this.say_so(content("charm " + p[1]).name + ": " + content("charm " + p[1]).about); }
    }
}
fn learn(k, skill) { if this.knows[k] == () { this.knows[k] = []; } if !this.knows[k].contains(skill) { this.knows[k].push(skill); if this.set[k] != () && this.set[k].len() < 2 { this.set[k].push(skill); } } }
fn join(k) {
    if this.friends.contains(k) { return; }
    this.friends.push(k);
    let skills = content("goo " + k).skills;
    let had = this.knows[k] ?? [];
    this.knows[k] = [skills[0], skills[1]];
    for s in had { this.learn(k, s); }
    this.set[k] = [skills[0], skills[1]];
    this.wear[k] = "";
    if this.crew.len() < 4 { this.crew.push(k); }
}

/* ---- Foes in the land ---- */

fn move_posts(seconds) {
    for i in 0..this.posts.len() {
        let p = this.posts[i];
        let far = distance(p.x, p.z, this.x, this.z);
        if far > 14.0 { continue; }
        p.tired = max(p.tired - seconds, 0.0);
        let from_home = distance(p.x, p.z, p.hx, p.hz);
        // It notices whoever comes close, follows for a while, slower than you, and goes back
        if !p.seen && far < 2.7 && p.tired <= 0.0 && this.still <= 0.0 && this.moving { p.seen = true; sound("ouch"); }
        if p.seen && (from_home > 3.4 || far > 5.0) { p.seen = false; p.tired = 2.5; }
        let to = if p.seen { [this.x, this.z] } else if from_home > 0.15 { [p.hx, p.hz] } else { () };
        if to != () {
            let d = max(distance(p.x, p.z, to[0], to[1]), 0.01);
            let step = setting("foe_pace") * (if p.seen { 1.0 } else { 0.7 }) * seconds;
            let mx = (to[0] - p.x) / d * min(step, d);
            let mz = (to[1] - p.z) / d * min(step, d);
            if this.is_open(p.x + mx, p.z, 0.3) { p.x += mx; }
            if this.is_open(p.x, p.z + mz, 0.3) { p.z += mz; }
            p.turn = atan(mx, mz) * 57.3;
        }
        this.posts[i] = p;
        if far < 0.95 && this.still <= 0.0 { this.meet_foes(p.id); return; }
    }
}

/* ---- Things to do nearby ---- */

fn look_near() {
    let best = ();
    let least = 1.55;
    for f in this.folk {
        let d = distance(f.x, f.z, this.x, this.z);
        if d >= least { continue; }
        least = d;
        best = #{ kind: "folk", l: f.l, k: f.k, x: f.x, z: f.z, says: switch f.l { "n" => "Read", "u" => "Hello?", "B" => "Face them", _ => "Talk" } };
    }
    if best != () { return best; }
    let r = this.z.floor().to_int();
    let c = this.x.floor().to_int();
    let d = this.main_way();
    // (What you look at comes first, then what's beside you)
    for at in [[d[0], d[1]], [0, -1], [1, 0], [-1, 0], [0, 1]] {
        let x = c + at[0];
        let z = r + at[1];
        let says = switch this.at(x, z) { "F" => "Rest", "/" | "\\" => "Turn", "L" => if this.hand { continue } else { "Take light" }, "l" => if this.hand { "Light it" } else { continue }, _ => continue };
        return #{ kind: this.at(x, z), x: x + 0.5, z: z + 0.5, says: says };
    }
    ()
}

fn use_near() {
    let n = this.near;
    if n == () { return; }
    this.stick_up();
    let r = n.z.floor().to_int();
    let c = n.x.floor().to_int();
    if n.kind != "folk" { this.way = [limit(n.x - this.x, -1.0, 1.0), limit(n.z - this.z, -1.0, 1.0)]; }
    switch n.kind {
        "F" => this.rest_at(r),
        "/" | "\\" => { this.rows[r][c] = if n.kind == "/" { "\\" } else { "/" }; sound("push"); this.shine(); }
        "L" => { this.rows[r][c] = "l"; this.hand = true; sound("tap"); this.light_floor(); }
        "l" => { this.rows[r][c] = "L"; this.hand = false; sound("mix"); this.light_floor(); }
        "folk" => this.talk_with(n.l)
    }
    if this.mode == "walk" { this.near = this.look_near(); }
}

fn rest_at(r) {
    let id = this.here(r);
    this.last_fire = id;
    if !this.lit.contains(id) { this.lit.push(id); sound("mix"); this.say_so("The campfire is lit. You can always come back to it."); }
    if r < this.trick_top() {
        if this.step[this.land] == 2 { this.step[this.land] = 3; this.find_goal(); }
        let t = content("talks")[this.land];
        if !this.told.contains("fire" + this.land) { this.tell("fire"); this.learn(t[0], t[1]); this.say_so("New skill for " + goo_name(t[0]) + ": " + content("skill " + t[1]).name); return; }
    }
    this.open_menu();
}

fn talk_with(l) {
    let n = this.land;
    switch l {
        "a" => {
            if this.healed[n] { this.say_again("a3"); return; }
            if this.step[n] == 0 { this.step[n] = 1; this.tell("a"); this.find_goal(); } else { this.say_again("a2"); }
        }
        "b" => { this.after = "fight b"; if this.told.contains("b" + n) { this.after = ""; this.meet_foes("b"); } else { if this.step[n] == 0 { this.step[n] = 1; } this.tell("b"); } }
        "B" => { if this.told.contains("boss" + n) { this.meet_foes("B"); } else { this.after = "fight B"; this.tell("boss"); } }
        "c" => { this.mode = "stall"; this.tell("c"); }
        "d" => {
            if this.has_taken("d") { this.say_again("d3"); }
            else if this.has_taken("i") {
                this.take("d"); this.tell("d2");
                let g = content("errands")[n];
                this.gain(if g == "jelly" { "jelly" } else { "charm " + g });
            }
            else { this.say_again("d"); }
        }
        "n" => this.say_again("n"),
        "u" => {
            this.take("u"); this.nobody += 1; this.coins += 10; this.say_again("u"); this.say_so("+10 buttons");
            for i in 0..this.folk.len() { if this.folk[i].l == "u" { this.rows[this.folk[i].z.floor().to_int()][this.folk[i].x.floor().to_int()] = "."; this.folk.remove(i); break; } }
        }
        _ => {}
    }
}

/* ---- Beginning and ending battles ---- */

fn meet_foes(id) {
    this.last_fight = id;
    // (Somebody new fights beside you from their very first battle, even when four are walking already)
    let guest = if id == "b" { content("folk")[this.land][3] } else { "" };
    if guest != "" && !this.friends.contains(guest) {
        this.join(guest);
        if !this.crew.contains(guest) { this.crew[3] = guest; }
    }
    this.begin(content("groups")[this.land][id], #{ ease: this.ease[this.here(id)] ?? 0, boss: id == "B" });
}

fn after_battle() {
    let won = this.b.phase == "won";
    let id = this.last_fight;
    let tower = this.b.tower;
    if tower {
        if won { this.most_floor = max(this.most_floor, this.floor); this.floor += 1; }
        this.mode = "tower"; this.b = ();
        return;
    }
    let coins = this.b.foes.len() * 3;
    this.b = (); this.mode = "walk"; this.still = 1.5;
    if !won {
        this.falls += 1;
        let f = this.last_fire;
        this.wake_at(this.land, if f.starts_with(this.land + " ") { f.sub_string(2) } else { "" });
        this.mode = "down";
        this.say_lines(content("tale")["down" + [3, 0, 1, 2][this.falls % min(this.friends.len(), 4)]]);
        return;
    }
    this.coins += coins;
    if id == "b" {
        this.step[this.land] = 2; this.take("b");
        for i in 0..this.folk.len() { if this.folk[i].l == "b" { this.rows[this.folk[i].z.floor().to_int()][this.folk[i].x.floor().to_int()] = "."; this.folk.remove(i); break; } }
        this.tell("b2"); this.find_goal(); return;
    }
    if id == "B" { this.after = "heal"; this.tell("won"); if !this.talking() { this.hush(); } return; }
    this.take(id);
    for i in 0..this.posts.len() { if this.posts[i].id == id { this.posts.remove(i); break; } }
}

// The color goes out from where the jar was opened, over the whole land
fn heal_place() { [10.5, 3.5] }
fn end_heal() {
    let n = this.land;
    if this.healed[n] { return; }
    this.healed[n] = true; this.step[n] = 4;
    if this.reached == n && n < 5 { this.reached = n + 1; }
    let x = this.x; let z = this.z;
    this.enter_land(n);
    this.x = x; this.z = min(z, 5.5); this.mode = "walk";
    if !this.is_open(this.x, this.z, 0.29) { let f = this.fires_of(n); this.wake_at(n, if f.len() > 0 { f[f.len() - 1] } else { "" }); }
    this.after = "home"; this.tell("color");
    if !this.talking() { this.hush(); }
}
fn walk_to(n) { this.enter_land(n); this.mode = "walk"; let f = this.fires_of(n); if f.len() > 0 { this.wake_at(n, f[0]); } this.tell("in"); }

fn finished() { false }
fn score() { this.most_floor }
fn status() {
    let l = content("lands")[this.land];
    if this.mode == "battle" { return "Battle, turn " + this.b.turn + ". " + counted(this.b.drops, "drop"); }
    if this.mode == "tower" { return "The tower, floor " + this.floor; }
    l.name + ". " + counted(this.coins, "button") + if this.goal == () { "" } else { ". " + this.goal.says }
}

/* ---- Battles ---- */
// `b` holds one: foes, crew, drops, whose turn it is (`phase`: you, foes, won, lost), and what's being played out (`now`, `line`).

fn mix_of(a, b) { switch a + b { "blueyellow" | "yellowblue" => "green", "yellowred" | "redyellow" => "orange", "bluered" | "redblue" => "purple", _ => "" } }
fn paint_sign(p) { switch p { "blue" => "drop", "yellow" => "sun", "red" => "petal", "green" => "leaf", "orange" => "star", "purple" => "heart", _ => "cloud" } }
fn mix_name(m) { switch m { "green" => "Tangle", "orange" => "Pop", _ => "Daydream" } }
fn grow_by(n, each) { n + (this.might() - 1) * each }
fn standing(f) { f.gone == "" }

// How a foe is, made harder or easier: `power` moves it from its own land to another's, for the tower
fn new_foe(k, power, ease) {
    let d = content("foe " + k);
    let by = 1.0;
    let hit = d.hit;
    if power > 0.0 {
        let boss = d.boss ?? 0;
        let sizes = [6.0, 8.6, 15.2, 21.6, 27.5, 33.0];
        let hits = [3.0, 4.4, 6.6, 8.4, 9.9, 11.7];
        let low = limit((power - 1.0).floor().to_int(), 0, 4);
        let part = power - 1.0 - low;
        by = (sizes[low] + (sizes[low + 1] - sizes[low]) * part) / sizes[d.lv - 1];
        hit = max((d.hit * (hits[low] + (hits[low + 1] - hits[low]) * part) / hits[d.lv - 1]).round().to_int(), 1);
    }
    if ease > 0 { by *= max(1.0 - ease * 0.15, 0.4); hit = max(hit - ease, 1); }
    let hp = max((d.hp * by).round().to_int(), 1);
    let glum = max((d.glum * by).round().to_int(), 1);
    #{ k: k, size: d.size, hp: hp, most: hp, glum: glum, top: glum, hit: hit, lv: if power > 0.0 { power.round().to_int() } else { d.lv }, boss: d.boss == 1, wish: d.wish, cycle: d.cycle, at: 0, shell: 0, paint: "", held: false, wary: 0, less: 0, turned: false, more: 0, plan: #{ kind: "nap", n: 0, to: 0 }, gone: "", hurt: 0.0, touched: false, granted: false, late: 0 }
}

fn begin(kinds, how) {
    let foes = [];
    for k in kinds { foes.push(this.new_foe(k, how.power ?? 0.0, how.ease ?? 0)); }
    // (Two of a kind don't do the same thing at the same time)
    for i in 1..foes.len() { if foes[i].k == foes[i - 1].k { foes[i].at = foes[i - 1].at + 1; } }
    let crew = [];
    let drops = 2;
    for k in this.crew {
        let g = content("goo " + k);
        let c = this.charm_of(k);
        let hp = this.hearts_of(k);
        drops += c.drops ?? 0;
        crew.push(#{ k: k, hp: hp, most: hp, paint: g.paint, power: this.might() + g.hit - 1 + (c.hit ?? 0), kind: this.might() + (c.cheer ?? 0), guard: c.guard ?? 0, calm: c.calm == 1, mix: c.mix ?? 0, mend: c.mend ?? 0, gives: c.give == 1, gave: false, last: c.last == 1, bubble: this.grow_by(c.start ?? 0, if c.start == () { 0 } else { 2 }), dodge: c.quick ?? 0, front: false, shade: 0, warm: 0, charge: 0, held: false, fluster: false, done: false, hurt: 0.0 });
    }
    let twist = how.twist ?? "none";
    this.b = #{ foes: foes, crew: crew, drops: if twist == "dry" { 0 } else { min(drops, 6) }, turn: 0, phase: "foes", pick: 0, skill: 0, line: [], now: (), t: 0.0, hit: false, nice: 0, losses: [], mixed: "", boss: how.boss == true, tower: how.tower == true, twist: twist, wait: 0.0, big: 0.0, said: "" };
    if twist == "painted" { for i in 0..foes.len() { this.b.foes[i].paint = ["blue", "yellow", "red"][(i + this.floor) % 3]; } }
    if twist == "grumpy" { for i in 0..foes.len() { this.b.foes[i].glum += 3; this.b.foes[i].top += 3; } }
    if twist == "shells" { for i in 0..foes.len() { this.b.foes[i].shell = 4; } }
    if twist == "cozy" { for i in 0..crew.len() { this.b.crew[i].bubble += 6; } }
    this.mode = "battle"; this.looking = false; this.stick_up();
    sound("bell");
    this.new_turn();
}

fn living(list) { let all = []; for i in 0..list.len() { if list[i].hp > 0 && (list[i].gone ?? "") == "" { all.push(i); } } all }
fn up_goos() { let all = []; for i in 0..this.b.crew.len() { if this.b.crew[i].hp > 0 { all.push(i); } } all }
fn up_foes() { let all = []; for i in 0..this.b.foes.len() { if this.b.foes[i].gone == "" { all.push(i); } } all }

fn new_turn() {
    this.b.turn += 1;
    // (After ten turns the gloom gathers, so no battle goes on forever)
    let anger = max(this.b.turn - 10, 0);
    for i in 0..this.b.crew.len() {
        let c = this.b.crew[i];
        if this.b.turn > 1 { c.bubble = 0; c.dodge = 0; }
        c.front = false; c.shade = 0; c.warm = 0; c.gave = false;
        c.done = c.hp <= 0 || c.held;
        c.stuck = c.held;
        c.held = false;
        c.dull = c.fluster; c.fluster = false;
        if c.hp > 0 && c.mend > 0 && this.b.turn > 1 { c.hp = min(c.hp + this.might(), c.most); }
        this.b.crew[i] = c;
    }
    let up = this.up_goos();
    for j in 0..this.b.foes.len() {
        let f = this.b.foes[j];
        if f.gone != "" { continue; }
        f.held = false; f.turned = false; f.less = 0; f.touched = false; f.granted = false;
        if f.wary > 0 { f.wary -= 1; }
        let what = f.cycle[f.at % f.cycle.len()];
        f.at += 1;
        let hit = f.hit + f.more + anger;
        let to = up[random(up.len())];
        let half = max((hit * 0.5).round().to_int(), 1);
        f.plan = switch what {
            "hit" => #{ kind: "hit", n: hit, to: to },
            "big" => #{ kind: "hit", n: hit * 2, to: to, big: true },
            "all" => #{ kind: "all", n: half, to: to },
            "all2" => #{ kind: "all", n: hit, to: to, big: true },
            "weak" => { let low = up[0]; for i in up { if this.b.crew[i].hp < this.b.crew[low].hp { low = i; } } #{ kind: "hit", n: hit, to: low } }
            "stick" | "fluster" => #{ kind: what, n: half, to: to },
            "shell" | "cover" => #{ kind: what, n: if what == "shell" { 2 + f.lv } else { 1 + f.lv }, to: j },
            "mend" => #{ kind: "mend", n: 2 + f.lv, to: j },
            "sip" => #{ kind: "sip", n: 2, to: j },
            "rouse" => #{ kind: "rouse", n: 1 + f.lv / 3, to: j },
            "copy" => #{ kind: "copy", n: 0, to: j },
            _ => #{ kind: what, n: 0, to: j }
        };
        if ["hit", "all", "stick", "fluster"].contains(f.plan.kind) { f.more = 0; }
        this.b.foes[j] = f;
    }
    // Whoever copies does as a neighbor does, to somebody of their own
    for j in 0..this.b.foes.len() {
        if this.b.foes[j].gone != "" || this.b.foes[j].plan.kind != "copy" { continue; }
        let other = ();
        for k in [j - 1, j + 1, j - 2, j + 2] { if other == () && k >= 0 && k < this.b.foes.len() && this.b.foes[k].gone == "" && this.b.foes[k].plan.kind != "copy" { other = this.b.foes[k].plan; } }
        let to = up[random(up.len())];
        this.b.foes[j].plan = if other == () || other.kind == "gather" || other.kind == "nap" || other.kind == "call" { #{ kind: "hit", n: max(this.b.foes[j].hit + anger - 2, 1), to: to } } else { #{ kind: other.kind, n: if other.big == true { this.b.foes[j].hit + anger } else { min(other.n, this.b.foes[j].hit + anger) }, to: to } };
    }
    this.b.phase = "you"; this.b.skill = 0;
    this.foresee();
    this.next_goo();
}

fn next_goo() {
    this.b.skill = 0;
    if this.b.phase != "you" { return; }
    let n = this.b.crew.len();
    for i in 0..n { let k = (this.b.pick + i) % n; if !this.b.crew[k].done { this.b.pick = k; return; } }
    // Everybody has had a go
    this.end_turn();
}
fn end_turn() {
    if this.b.phase != "you" { return; }
    this.b.phase = "foes";
    for j in this.up_foes() { this.b.line.push(#{ what: "foe", j: j }); }
    this.b.line.push(#{ what: "end" });
    if this.instant { this.play_all(); }
}

// What the foes' turn will take from each goo, found by playing it on a copy
fn foresee() {
    if this.b.phase != "you" { return; }
    let keep = this.b;
    this.mute = true;
    for j in 0..this.b.foes.len() { this.foe_does(j, 0); }
    let losses = [];
    for i in 0..keep.crew.len() { losses.push(keep.crew[i].hp - this.b.crew[i].hp); }
    this.b = keep;
    this.mute = false;
    this.b.losses = losses;
}

/* ---- What skills do ---- */

// The skills of the goo whose turn it is: its own hit, a kind word, and the two it brought
fn skills_now(i) {
    let c = this.b.crew[i];
    let all = [#{ id: "hit", name: content("goo " + c.k).base, cost: 0, to: "foe", hit: 1, sign: "arrow", about: "{h} to a foe" + (if c.paint == "clear" { ", and its paint spreads to the rest." } else { ", with " + c.paint + "." }) + " Gives a drop." }, #{ id: "cheer", name: "Cheer", cost: 0, to: "foe", cheer: 1, hug: 1, sign: "heart", about: "A kind word cheers a foe up by {c}. Gives a drop." }];
    for s in this.set[c.k] { let one = content("skill " + s); one.id = s; all.push(one); }
    all
}
fn hit_of(c, sk) { if sk.hit == () { 0 } else { sk.hit + c.power + c.warm + c.charge } }
fn cheer_of(c, sk) { if sk.cheer == () { 0 } else { sk.cheer - 1 + c.kind } }
fn about_now(c, sk) {
    let words = sk.about;
    words.replace("{h}", "" + max(this.hit_of(c, sk), 1));
    words.replace("{c}", "" + this.cheer_of(c, sk));
    words.replace("{w}", "" + this.grow_by(sk.warm ?? 0, 1));
    words.replace("{e}", "" + this.grow_by(sk.heal ?? 0, 2));
    words.replace("{l}", "" + this.grow_by(sk.late ?? 0, 3));
    words.replace("stops 3", "stops " + this.grow_by(3, 2)); words.replace("stops 2", "stops " + this.grow_by(2, 2)); words.replace("bubble of 3", "bubble of " + this.grow_by(3, 2));
    words.replace("does 1 less", "does " + this.grow_by(1, 1) + " less"); words.replace("does 3 less", "does " + this.grow_by(3, 1) + " less"); words.replace("does 2 less", "does " + this.grow_by(2, 1) + " less");
    words
}
fn can_use(i, s) { let all = this.skills_now(i); s < all.len() && this.can_do(i, s, all[s]) }
fn can_do(i, s, sk) {
    let c = this.b.crew[i];
    if c.done { return false; }
    if sk.cost > this.b.drops || (s > 1 && c.dull == true) { return false; }
    if sk.to == "done" { for k in 0..this.b.crew.len() { if k != i && this.b.crew[k].done && this.b.crew[k].hp > 0 && this.b.crew[k].stuck != true { return true; } } return false; }
    if sk.encore == 1 && this.b.mixed == "" { return false; }
    true
}
// Whether a skill can be used on somebody: "f2" is a foe, and "g1" a goo
fn can_aim(i, sk, at) {
    let n = parse_int(at.sub_string(1));
    if at.starts_with("f") { return n < this.b.foes.len() && this.b.foes[n].gone == "" && ["foe", "any", "foes"].contains(sk.to); }
    if n >= this.b.crew.len() { return false; }
    let c = this.b.crew[n];
    switch sk.to { "friend" => c.hp > 0, "any" => true, "friends" | "self" => c.hp > 0, "done" => n != i && c.done && c.hp > 0 && c.stuck != true, _ => false }
}
fn needs_aim(sk) { ["foe", "friend", "any", "done"].contains(sk.to) }

fn use_skill(at) {
    let i = this.b.pick;
    if this.b.phase != "you" || !this.can_use(i, this.b.skill) { return false; }
    let sk = this.skills_now(i)[this.b.skill];
    if !this.can_aim(i, sk, at) { return false; }
    this.b.drops -= sk.cost;
    this.b.crew[i].done = true;
    this.b.line.push(#{ what: "goo", i: i, sk: sk, at: at });
    if this.instant { this.play_all(); }
    true
}

fn noise(name) { if !this.mute { sound(name); } }
// Words that rise over somebody
fn over(at, words, color) {
    if this.mute || this.instant { return; }
    let p = this.place_of(at);
    this.look_battle();
    rise_at(words, p[0], p[1] + 0.9, p[2], 0.07, color);
}
fn splat(at, color, count) {
    if this.mute || this.instant { return; }
    let p = this.place_of(at);
    this.look_battle();
    let s = on_screen(p[0], p[1] * 0.5, p[2]);
    if s != () { burst(s.x, s.y, color, count); }
}

// Everything a goo does to one it's aimed at. `nice` is 1 when the tap came just in time.
fn goo_does(i, sk, at, nice) {
    let drops = if sk.cost == 0 { 1 + (sk.drops ?? 0) } else { 0 };
    if sk.cost == 0 && this.b.crew[i].gives && !this.b.crew[i].gave { drops += 1; this.b.crew[i].gave = true; }
    this.b.drops = min(this.b.drops + drops, 6);
    let foes = if sk.to == "foes" { this.up_foes() } else if at.starts_with("f") { [parse_int(at.sub_string(1))] } else { [] };
    let goos = if sk.to == "friends" { this.up_goos() } else if sk.to == "self" { [i] } else if at.starts_with("g") { [parse_int(at.sub_string(1))] } else { [] };
    let c = this.b.crew[i];
    for j in foes { this.to_foe(i, c, sk, j, nice); }
    for g in goos { this.to_goo(sk, g, nice); }
    if sk.hit != () { this.b.crew[i].charge = 0; }
}

fn to_foe(i, c, sk, j, nice) {
    if this.b.foes[j].gone != "" { return; }
    let paint = sk.coat ?? if sk.hit != () { c.paint } else { "" };
    if sk.less != () { this.b.foes[j].less += this.grow_by(sk.less, 1); }
    if sk.late != () { this.b.foes[j].late += this.grow_by(sk.late, 3); this.over("f" + j, "Parcel!", "gold"); }
    if sk.stop == 1 { this.b.foes[j].held = true; this.over("f" + j, "Shhh", "light"); this.noise("cheer"); }
    if sk.turned == 1 {
        let others = this.up_foes().len() > 1;
        if others && ["hit", "all", "stick", "fluster"].contains(this.b.foes[j].plan.kind) { this.b.foes[j].turned = true; } else { this.b.foes[j].less += this.grow_by(3, 1); }
        this.over("f" + j, "Dazzled", "gold"); this.noise("mix");
    }
    if sk.borrow == 1 && this.b.foes[j].shell > 0 {
        let low = i; for g in this.up_goos() { if this.b.crew[g].hp < this.b.crew[low].hp { low = g; } }
        this.b.crew[low].bubble += this.b.foes[j].shell; this.b.foes[j].shell = 0;
    }
    if sk.clean == 1 { this.b.foes[j].shell = 0; }
    if sk.encore == 1 { this.mix_on(j, this.b.mixed, c.mix, c); }
    let cheer = if sk.cheer == () { 0 } else { this.cheer_of(c, sk) + nice };
    if sk.peek == 1 && this.b.foes[j].paint != "" { this.b.foes[j].paint = ""; cheer += 2; }
    if sk.snack == 1 && this.b.foes[j].wish == "snack" { this.grant(j); }
    if sk.hug == 1 && this.b.foes[j].wish == "hug" { this.grant(j); }
    if cheer > 0 { this.soothe(j, cheer); }
    for time in 0..(sk.times ?? 1) {
        if this.b.foes[j].gone != "" { return; }
        if paint == "clear" { this.spread(j, c); } else if paint != "" { this.paint_on(j, paint, c); }
        if sk.hit != () {
            this.damage(j, max(this.hit_of(c, sk), 1) + nice);
            if sk.to == "foe" && sk.id == "hit" && content("foe " + this.b.foes[j].k).thorns == 1 && this.b.crew[i].hp > 1 && this.b.foes[j].gone == "" { this.b.crew[i].hp -= 1; this.over("g" + i, "-1", "bad"); }
        }
    }
}

fn to_goo(sk, g, nice) {
    let c = this.b.crew[g];
    if sk.heal != () { let n = this.grow_by(sk.heal, 2) + nice; if c.hp <= 0 { c.done = true; } c.hp = min(c.hp + n, c.most); this.over("g" + g, "+" + n, "good"); this.noise("cheer"); }
    if sk.bubble != () { c.bubble += this.grow_by(sk.bubble, 2) + nice; this.noise("block"); }
    if sk.wash == 1 { if c.stuck == true { c.stuck = false; c.done = false; } c.dull = false; }
    if sk.front == 1 { for k in 0..this.b.crew.len() { this.b.crew[k].front = false; } c.front = true; }
    if sk.dodge != () { c.dodge += sk.dodge; }
    if sk.shade != () { c.shade += this.grow_by(sk.shade, 1); }
    if sk.warm != () { c.warm += this.grow_by(sk.warm, 1); }
    if sk.charge != () { c.charge = this.grow_by(sk.charge, 2); this.over("g" + g, "One... two...", "light"); }
    if sk.again == 1 { c.done = false; this.over("g" + g, "Again!", "gold"); this.noise("cheer"); }
    this.b.crew[g] = c;
}

fn paint_on(j, paint, c) {
    let f = this.b.foes[j];
    if f.gone != "" { return; }
    if f.wish == paint { this.grant(j); }
    if this.b.foes[j].gone != "" { return; }
    let m = mix_of(f.paint, paint);
    if m == "" { this.b.foes[j].paint = paint; } else { this.b.foes[j].paint = ""; this.mix_on(j, m, c.mix, c); }
}
// Um has no paint, but what one foe wears goes onto all the others
fn spread(j, c) {
    let paint = this.b.foes[j].paint;
    if paint == "" { return; }
    for k in this.up_foes() { if k != j { this.paint_on(k, paint, c); } }
}

fn mix_on(j, m, more, c) {
    this.b.mixed = m;
    let n = this.might() + 1 + more;
    this.over("f" + j, mix_name(m) + "!", m); this.splat("f" + j, m, 16); this.noise("mix");
    if this.b.foes[j].wish == "mix" { this.grant(j); }
    switch m {
        "green" => {
            if this.b.foes[j].boss { this.b.foes[j].less += n + 1; }
            else if this.b.foes[j].wary > 0 { this.damage(j, n); }
            else { this.b.foes[j].held = true; this.b.foes[j].wary = 2; }
        }
        "orange" => { this.damage(j, n); for k in this.up_foes() { if k != j { this.damage(k, n - 1); } } }
        _ => { this.b.foes[j].less += n - 1; this.soothe(j, n); }
    }
}

fn damage(j, n) {
    let f = this.b.foes[j];
    if f.gone != "" { return; }
    f.touched = true;
    let stop = min(f.shell, n);
    f.shell -= stop; n -= stop;
    f.hp -= n; f.hurt = 1.0;
    this.over("f" + j, if n == 0 { "Clink" } else { "-" + n }, if n == 0 { "light" } else { "bad" });
    this.noise(if n == 0 { "block" } else { "hit" });
    if f.hp <= 0 { f.hp = 0; f.gone = "beaten"; f.plan = #{ kind: "nap", n: 0, to: j }; }
    this.b.foes[j] = f;
    if f.gone != "" { this.splat("f" + j, content("foe " + f.k).color, 22); this.noise("pop"); this.left(j); }
}

fn grant(j) {
    if this.b.foes[j].granted || this.b.foes[j].gone != "" { return; }
    this.b.foes[j].granted = true;
    this.over("f" + j, "Just what I wished for!", "purple");
    this.soothe(j, this.might() + 1);
}

// Cheers a foe up. All the way, and what it was about to do, it does to its own side, or for yours.
fn soothe(j, n) {
    let f = this.b.foes[j];
    if f.gone != "" || n <= 0 { return; }
    f.glum -= n;
    this.b.foes[j] = f;
    this.noise("cheer"); this.splat("f" + j, "purple", 8);
    if f.glum > 0 { return; }
    this.b.foes[j].glum = 0; this.b.foes[j].gone = "friend";
    if !this.mute { this.book[f.k] = (this.book[f.k] ?? 0) + 1; }
    this.over("f" + j, "A friend!", "gold"); this.splat("f" + j, "gold", 30); this.noise("find");
    let p = f.plan;
    if ["hit", "all", "stick", "fluster"].contains(p.kind) && !f.held && this.b.phase == "you" {
        let best = -1;
        for k in this.up_foes() { if best < 0 || this.b.foes[k].hp > this.b.foes[best].hp { best = k; } }
        if p.kind == "all" { for k in this.up_foes() { this.damage(k, p.n); } } else if best >= 0 { this.damage(best, p.n); }
    } else if p.kind == "mend" || p.kind == "shell" || p.kind == "cover" { for g in this.up_goos() { this.b.crew[g].bubble += 2 + f.lv / 2; } }
    else { this.b.drops = min(this.b.drops + 2, 6); }
    this.left(j);
}

// The King has a second go in him, when he's given up the first
fn left(j) {
    let then = content("foe " + this.b.foes[j].k).then;
    if then == () || this.mute { return; }
    let f = this.new_foe(then, 0.0, this.ease[this.here("B")] ?? 0);
    f.wary = 1;
    this.b.foes[j] = f;
    this.over("f" + j, "I'm NOT tired!", "light"); this.noise("boom");
    if !this.instant { shake(0.6); }
}

/* ---- What foes do ---- */

fn foe_does(j, nice) {
    let f = this.b.foes[j];
    if f.gone != "" { return; }
    if f.held { this.over("f" + j, "Tied up", "green"); return; }
    let p = f.plan;
    let n = max(p.n - f.less, 0);
    if f.turned && ["hit", "all", "stick", "fluster"].contains(p.kind) {
        let best = -1;
        for k in this.up_foes() { if k != j && (best < 0 || this.b.foes[k].hp > this.b.foes[best].hp) { best = k; } }
        if best >= 0 { if p.kind == "all" { for k in this.up_foes() { if k != j { this.damage(k, n); } } } else { this.damage(best, n); } return; }
    }
    switch p.kind {
        "hit" | "stick" | "fluster" => {
            let i = this.who_takes(p.to);
            if i < 0 { return; }
            let took = this.hurt(i, max(n - nice, 0));
            if took >= 0 {
                if p.kind == "stick" && !this.b.crew[i].calm { this.b.crew[i].held = true; this.over("g" + i, "Held!", "light"); }
                if p.kind == "fluster" && !this.b.crew[i].calm { this.b.crew[i].fluster = true; this.over("g" + i, "Flustered!", "light"); }
            }
            if took <= 0 && f.wish == "brave" { this.grant(j); }
        }
        "all" => {
            let most = 0;
            for i in this.up_goos() { most = max(most, this.hurt(i, max(n - nice, 0))); }
            if most <= 0 && f.wish == "brave" { this.grant(j); }
            this.shake_it();
        }
        "shell" => { this.b.foes[j].shell += n; this.noise("block"); }
        "cover" => { for k in this.up_foes() { this.b.foes[k].shell += n; } this.noise("block"); }
        "mend" => { let low = j; for k in this.up_foes() { if this.b.foes[k].most - this.b.foes[k].hp > this.b.foes[low].most - this.b.foes[low].hp { low = k; } } this.b.foes[low].hp = min(this.b.foes[low].hp + n, this.b.foes[low].most); this.over("f" + low, "+" + n, "good"); this.noise("cheer"); }
        "sip" => { this.b.drops = max(this.b.drops - n, 0); this.over("f" + j, "Slurp", "blue"); this.noise("push"); }
        "rouse" => { for k in this.up_foes() { if k != j { this.b.foes[k].more += p.n; } } this.over("f" + j, "Come on!", "orange"); this.noise("boom"); }
        "wash" => { for k in this.up_foes() { this.b.foes[k].paint = ""; } this.over("f" + j, "Wiped clean", "light"); this.noise("push"); }
        "gather" => { this.over("f" + j, "Grrr...", "orange"); this.noise("push"); }
        "call" => if !this.mute && this.up_foes().len() < 4 {
            let d = this.new_foe(content("foe " + f.k).calls ?? "drip", 0.0, 0);
            let at = -1;
            for k in 0..this.b.foes.len() { if this.b.foes[k].gone != "" { at = k; } }
            if at < 0 { this.b.foes.push(d); } else { this.b.foes[at] = d; }
            this.over("f" + j, "All hands!", "light"); this.noise("bell");
        }
        _ => this.over("f" + j, "Zzz", "light")
    }
}
fn shake_it() { if !this.mute && !this.instant { shake(0.25); } }

// Whoever stands in front takes what's meant for one goo
fn who_takes(to) {
    let up = this.up_goos();
    for i in up { if this.b.crew[i].front { return i; } }
    if up.contains(to) { to } else if up.len() > 0 { up[0] } else { -1 }
}

// How much a goo really loses, or -1 when it slipped away
fn hurt(i, n) {
    let c = this.b.crew[i];
    if c.dodge > 0 { this.b.crew[i].dodge -= 1; this.over("g" + i, "Missed!", "light"); this.noise("push"); return -1; }
    n = max(n - c.shade - c.guard, 0);
    let stop = min(c.bubble, n);
    c.bubble -= stop; n -= stop;
    c.hp -= n;
    if c.hp <= 0 && c.last { c.hp = 1; c.last = false; }
    if n > 0 { c.hurt = 1.0; }
    if c.hp <= 0 { c.hp = 0; c.front = false; }
    this.b.crew[i] = c;
    this.over("g" + i, if n == 0 { "Blocked!" } else { "-" + n }, if n == 0 { "light" } else { "bad" });
    this.noise(if n == 0 { "block" } else { "ouch" });
    n
}

// After the foes' turn: parcels burst, and those who only wished to be left alone feel better
fn end_of_turn() {
    for j in 0..this.b.foes.len() {
        let f = this.b.foes[j];
        if f.gone == "" && f.late > 0 { this.b.foes[j].late = 0; this.damage(j, f.late); }
        if this.b.foes[j].gone == "" && f.wish == "rest" && !f.touched { this.grant(j); }
    }
}

/* ---- Everybody sticks together ---- */

fn can_join() { if this.b.phase != "you" || this.b.drops < 6 { return false; } let n = 0; for c in this.b.crew { if c.hp > 0 { if c.done { return false; } n += 1; } } n > 1 }
fn big_does(how, nice) {
    let n = 0; let power = 0; let kind = 0;
    for c in this.b.crew { if c.hp > 0 { n += 1; power += c.power; kind += c.kind; } }
    for j in this.up_foes() { if how == "splat" { this.damage(j, power + 1 + nice); } else { this.soothe(j, kind + nice); } }
    for g in this.up_goos() { this.b.crew[g].bubble += this.grow_by(2, 1); this.b.crew[g].done = true; }
    this.shake_it();
}
fn join_up(how) {
    if !this.can_join() { return false; }
    this.b.drops = 0;
    this.b.line.push(#{ what: "big", how: how });
    this.b.together = false;
    if this.instant { this.play_all(); }
    true
}

/* ---- Playing it out ---- */

// How long each thing takes, and when it lands
fn time_of(e) { switch e.what { "goo" => [0.26, 0.55], "foe" => [0.42, 0.72], "big" => [0.75, 1.2], _ => [0.1, 0.25] } }

fn land_it(e, nice) {
    switch e.what {
        "goo" => this.goo_does(e.i, e.sk, e.at, nice),
        "foe" => this.foe_does(e.j, nice),
        "big" => this.big_does(e.how, nice),
        _ => this.end_of_turn()
    }
}
fn is_over() {
    if this.up_foes().len() == 0 { this.b.phase = "won"; } else if this.up_goos().len() == 0 { this.b.phase = "lost"; } else { return false; }
    this.b.line = []; this.b.wait = 0.0;
    if !this.instant { sound(if this.b.phase == "won" { "win" } else { "lose" }); if this.b.phase == "won" { fireworks(["blue", "yellow", "red", "purple"], 0.45); } }
    true
}
// Once something has been played: what comes next
fn after_it(e) {
    if this.is_over() { return; }
    if e.what == "end" { this.new_turn(); }
    else if this.b.phase == "you" && this.b.line.len() == 0 { this.foresee(); this.next_goo(); }
}
fn play_all() { while this.b.line.len() > 0 { let e = this.b.line.remove(0); this.land_it(e, 0); this.after_it(e); } }

fn tap_in_time() {
    let e = this.b.now;
    if e == () || this.b.hit { return true; }
    let left = this.time_of(e)[0] - this.b.t;
    if left < 0.2 && this.b.nice == 0 { this.b.nice = 1; } else if this.b.nice == 0 { this.b.nice = -1; }
    true
}

fn battle_frame(seconds) {
    let b = this.b;
    for j in 0..this.b.foes.len() { if this.b.foes[j].hurt > 0.0 { this.b.foes[j].hurt = max(this.b.foes[j].hurt - seconds * 3.0, 0.0); } }
    for i in 0..this.b.crew.len() { if this.b.crew[i].hurt > 0.0 { this.b.crew[i].hurt = max(this.b.crew[i].hurt - seconds * 3.0, 0.0); } }
    if this.b.phase == "won" || this.b.phase == "lost" { this.b.wait += seconds; return; }
    if this.b.now == () {
        if this.b.line.len() == 0 { return; }
        this.b.now = this.b.line.remove(0); this.b.t = 0.0; this.b.hit = false; this.b.nice = 0;
        // (Whoever is gone by now does nothing, without a wait)
        let e = this.b.now;
        if e.what == "foe" && this.b.foes[e.j].gone != "" { this.b.now = (); }
        return;
    }
    let e = this.b.now;
    let times = this.time_of(e);
    this.b.t += seconds * if this.quick { 1.9 } else { 1.0 };
    if !this.b.hit && this.b.t >= times[0] {
        this.b.hit = true;
        let nice = if this.b.nice == 1 && e.what != "end" { 1 } else { 0 };
        if nice == 1 { sound("nice"); this.over(if e.what == "foe" { "g" + max(this.who_takes(this.b.foes[e.j].plan.to), 0) } else if e.what == "goo" { "g" + e.i } else { "g0" }, "Nice!", "gold"); }
        this.land_it(e, nice);
    }
    if this.b.t >= times[1] { this.b.now = (); this.after_it(e); }
}

/* ---- The tower ---- */

fn make(plan) {
    let n = plan.number;
    let kinds = ["mope", "prick", "muff", "clink", "huff", "rattle", "barn", "driz", "nip", "duff", "glare", "cact", "heck", "under5", "hand5", "cap", "lamp6", "snuff", "yawn"];
    let foes = [];
    let boss = n % 5 == 0;
    let count = limit(plan.count.round().to_int(), 2, 4);
    if boss { foes.push(plan.boss); count = min(count - 1, 2); }
    let helpers = 0;
    for i in 0..count {
        let k = kinds[random(kinds.len())];
        // (Not three of a kind, and not only helpers with nobody to help)
        if ["muff", "rattle", "lamp6"].contains(k) { helpers += 1; if helpers > 1 { return (); } }
        let same = 0; for f in foes { if f == k { same += 1; } }
        if same > 1 { return (); }
        foes.push(k);
    }
    if foes[0] == "under5" && foes.len() < 2 { return (); }
    #{ foes: foes, power: plan.power - (if boss { 1.2 } else { 0.0 }) - (if foes.len() == 4 { 0.7 } else { 0.0 }), twist: if boss { "none" } else { plan.twist }, look: parse_int(plan.look), boss: boss }
}
fn climb() {
    let l = make_level(this.floor);
    this.last_fight = "";
    this.begin(l.foes, #{ power: l.power, twist: l.twist, tower: true, boss: l.boss, ease: this.ease["tower"] ?? 0 });
}
fn twist_says(t) { switch t { "painted" => "Everybody is wearing paint already.", "cozy" => "Your goos begin in bubbles.", "dry" => "You begin with no drops.", "grumpy" => "They're sadder than usual.", "shells" => "They begin in shells.", _ => "Nothing up its sleeve." } }

/* ---- A demo ---- */

// A land with the friends who'd be along by then: the road north of the town, with a battle, and then the keeper of its color
fn watch_start() {
    let n = random(9000) / 7 % 6;
    for i in 0..n { this.healed[i] = true; this.step[i] = 4; }
    this.reached = n; this.step[n] = 2; this.jelly = n + 1; this.coins = 20 * n;
    for i in 0..n + 1 { this.join(content("folk")[i][3]); }
    this.crew = ["you"]; for k in shuffled(this.friends.filter(|k| k != "you")) { if this.crew.len() < 4 { this.crew.push(k); } }
    let charms = ["scarf", "spoon", "bunny", "wand"]; for i in 0..min(this.crew.len(), n) { this.charms.push(charms[i]); this.wear[this.crew[i]] = charms[i]; }
    // (Foes who go easier, for shorter battles)
    let all = content("groups"); for l in n..all.len() { for id in all[l].keys() { this.ease[l + " " + id] = 2; } }
    this.told = ["trick"]; this.hush(); this.enter_land(n); this.told.push("trick" + n);
    this.demo_to = (); this.demo_do = []; this.demo_try = 0; this.demo_wins = 0;
}
fn next_press() {
    switch this.mode {
        "walk" => {
            if this.demo_wins == 1 {
                // (Up to the campfire past the trick)
                this.demo_wins = 2; this.demo_to = (); this.step[this.land] = 3;
                for z in 0..this.trick_top() { if this.rows[z].contains("F") { this.last_fire = this.here(z); this.lit.push(this.last_fire); this.wake_at(this.land, "" + z); } }
                return ["wait", 0.6];
            }
            if this.near != () && this.demo_to != () && this.demo_to[2] == "B" && this.near.l == "B" { this.demo_steer(0.0, 0.0); return ["spot", "use"]; }
            return ();
        }
        "down" => { this.demo_to = (); return ["spot", "again"]; }
        "card" => { if this.demo_wins == 9 { return "next"; } this.demo_wins = 9; return ["wait", 3.5]; }
        "battle" => {}
        _ => return ()
    }
    this.demo_to = ();
    if this.b.phase == "won" || this.b.phase == "lost" { if this.b.wait < 2.0 { return (); } if this.b.phase == "won" { this.demo_wins += 1; } this.demo_do = []; this.demo_try = 0; return ["spot", "on"]; }
    // (A tap just as a hit lands, now and then)
    if this.b.now != () && !this.b.hit && this.b.nice == 0 && this.b.now.what != "end" && this.time_of(this.b.now)[0] - this.b.t < 0.13 && random(2) == 0 { return #{ act: ["press", 0.5, 0.75], aim: 0.0, rest: 0.0 }; }
    if !this.battle_ready() { return (); }
    if this.demo_do.len() == 0 { this.demo_think(); return if this.demo_do.len() == 0 { () } else { ["wait", 0.15] }; }
    let id = this.demo_do.remove(0);
    if this.demo_do.len() == 0 { this.demo_try = 0; }
    #{ act: ["spot", id], aim: if this.demo_do.len() == 0 { 0.55 } else { 0.4 }, rest: 0.15 }
}
// Tries a skill of the goo whose turn it is on everybody, on a copy, and keeps the best. One skill at a time, so it's never slow
fn demo_think() {
    let i = this.b.pick; let s = this.demo_try; let keep = this.b; let all = this.skills_now(i);
    if s == 0 { this.demo_best = [-9999.0, ["end"]]; }
    if s < all.len() {
        let sk = all[s]; this.demo_try += 1;
        if !this.can_do(i, s, sk) { return; }
        let ats = []; for j in this.up_foes() { ats.push("f" + j); } for g in 0..keep.crew.len() { ats.push("g" + g); }
        for at in ats {
            if !this.can_aim(i, sk, at) || sk.to == "self" && at != "g" + i { continue; }
            this.mute = true; this.b.drops -= sk.cost; this.b.crew[i].done = true; this.goo_does(i, sk, at, 0); this.foresee();
            let worth = this.demo_worth(); this.b = keep; this.mute = false;
            if worth > this.demo_best[0] { this.demo_best = [worth, if needs_aim(sk) { if s == 0 && keep.skill == 0 { [at] } else { ["s" + s, at] } } else if keep.skill == s { ["s" + s] } else { ["s" + s, "s" + s] }]; }
            if !needs_aim(sk) { break; }
        }
        return;
    }
    if this.can_join() {
        for how in ["splat", "hug"] {
            this.mute = true; this.b.drops = 0; this.big_does(how, 0); this.foresee(); let worth = this.demo_worth() + 6.0; this.b = keep; this.mute = false;
            if worth > this.demo_best[0] { this.demo_best = [worth, ["together", how]]; }
        }
    }
    this.demo_do = this.demo_best[1];
}
// How good things are for the goos
fn demo_worth() {
    let b = this.b; let worth = if this.up_foes().len() == 0 { 500.0 } else { 0.0 };
    for i in 0..b.crew.len() {
        let c = b.crew[i]; let left = c.hp - if worth > 400.0 { 0 } else { min(b.losses[i] ?? 0, c.hp) };
        worth += left * 1.0 + if left <= 0 { -14.0 } else { c.charge * 0.7 + (if c.done { 0.0 } else { c.warm * 1.0 }) + 6.0 * min(left * 1.0 / c.most, 0.5) };
    }
    worth += b.drops * 0.7;
    for f in b.foes {
        if f.gone != "" { continue; }
        let hp = f.hp + f.shell * 0.4; let glum = f.glum * 1.0;
        worth -= 9.0 + min(hp, glum) * 1.25 + max(hp, glum) * 0.25 + if f.k == "king" { 120.0 } else { 0.0 };
        worth += f.late * 0.9 + if f.paint == "" { 0.0 } else { 0.8 };
    }
    worth
}
// Walks to the nearest thing on the road, around foes unless it's them it's after
fn demo_walk() {
    if this.slide != () || this.demo_wins == 1 || this.demo_wins > 2 { this.demo_steer(0.0, 0.0); return; }
    let c = this.x.floor().to_int(); let r = this.z.floor().to_int(); let top = if r < this.trick_top() { 0 } else { this.trick_top() + 14 };
    if this.demo_to != () { let to = this.demo_to; if to[2] == "*" || to[2] == "C" { if this.rows[to[1]][to[0]] != to[2] { this.demo_to = (); } } }
    if this.demo_to == () {
        let all = []; let rows = this.demo_rows(false);
        for z in top..if top == 0 { 7 } else { this.rows.len() } { for x in 0..21 { let c = this.rows[z][x]; if c == "*" || c == "C" { all.push([x, z, c]); } } }
        for f in this.folk { if f.l == "B" && top == 0 { all.push([f.x.floor().to_int(), f.z.floor().to_int(), "B"]); } }
        for p in this.posts { if p.hz > top { all.push([p.hx.floor().to_int(), p.hz.floor().to_int(), "post"]); } }
        let least = 999;
        for a in all { let n = route(if a[2] == "post" { this.demo_rows(true) } else { rows }, [r, c], [a[1], a[0]]).len(); if n > 0 && n < least { least = n; this.demo_to = a; } }
        if this.demo_to == () { return; }
        this.demo_way = [];
    }
    let to = this.demo_to;
    if this.demo_way.len() < 2 || this.demo_way[0] != [r, c] {
        if this.demo_way.len() > 2 && this.demo_way[1] == [r, c] { this.demo_way.remove(0); } else { this.demo_way = route(this.demo_rows(to[2] == "post"), [r, c], [to[1], to[0]]); }
    }
    let next = if this.demo_way.len() > 1 { this.demo_way[1] } else { [to[1], to[0]] };
    let dx = next[1] + 0.5 - this.x; let dz = next[0] + 0.5 - this.z;
    // (Onto the line between the two squares first, so no corner is caught on)
    if next[1] != c && abs(dz) > 0.2 { dx = 0.0; } else if next[1] == c && abs(dx) > 0.2 { dz = 0.0; }
    let far = max(distance(0, 0, dx, dz), 0.01); this.demo_steer(dx / far, dz / far);
}
fn demo_rows(close) {
    let rows = [];
    for z in 0..this.rows.len() {
        let near = []; if !close { for p in this.posts { if abs(p.hz - z - 0.5) < 3.0 { near.push(p); } } }
        let row = "";
        for x in 0..21 { let c = this.rows[z][x]; let shut = stops(c, this.flip) || c == "'" || c == "D" || c == "p"; for p in near { if distance(p.hx, p.hz, x + 0.5, z + 0.5) < 3.0 { shut = true; } } row += if shut { "#" } else { "." }; }
        rows.push(row);
    }
    rows
}

/* ---- What can be pressed ---- */

fn battle_ready() { this.b.phase == "you" && this.b.now == () && this.b.line.len() == 0 }
fn battle_key(key) {
    if this.b.phase == "won" || this.b.phase == "lost" { if (key == " " || key == "Enter") && this.b.wait > 0.6 { sound("tap"); this.after_battle(); return true; } return false; }
    if this.looking { if ["Enter", " ", "Escape", "Backspace", "e"].contains(key) { this.looking = false; return true; } return false; }
    if !this.battle_ready() { return if key == " " || key == "Enter" { this.tap_in_time() } else { false }; }
    switch key {
        "1" | "2" | "3" | "4" => { let s = parse_int(key) - 1; this.press_skill(s); true }
        "5" => { this.b.together = this.can_join() && this.b.together != true; true }
        "q" | "Tab" => { this.turn_to(1); true }
        "n" => { this.end_turn(); true }
        "e" => { this.looking = true; true }
        "Backspace" | "Escape" => { this.b.skill = 0; this.b.together = false; true }
        _ => false
    }
}
fn turn_to(by) { let n = this.b.crew.len(); for k in 1..n { let i = (this.b.pick + k * by) % n; if !this.b.crew[i].done { this.b.pick = i; this.b.skill = 0; sound("tap"); return; } } }
// Choosing a skill, and pressing one that needs nobody chosen again, uses it
fn press_skill(s) {
    let i = this.b.pick;
    if !this.can_use(i, s) { let all = this.skills_now(i); if s < all.len() { this.b.skill = s; } return; }
    let sk = this.skills_now(i)[s];
    if this.b.skill == s && !needs_aim(sk) { this.use_skill(if sk.to == "foes" { "f" + this.up_foes()[0] } else { "g" + if this.b.crew[i].hp > 0 { i } else { this.up_goos()[0] } }); return; }
    this.b.skill = s; this.b.together = false; sound("tap");
}
fn press_someone(at) {
    let i = this.b.pick;
    let sk = this.skills_now(i)[this.b.skill];
    // (A tap on a friend whose turn it still is turns to them, unless the skill chosen is for friends)
    if this.can_use(i, this.b.skill) && this.can_aim(i, sk, at) && !(sk.to == "self" && at != "g" + i) { this.use_skill(at); return; }
    if at.starts_with("g") { let n = parse_int(at.sub_string(1)); if n < this.b.crew.len() && !this.b.crew[n].done { this.b.pick = n; this.b.skill = 0; sound("tap"); } }
}

fn look_battle() { camera(0.0, 6.3, 10.4, 0.0, -0.75, 1.0, 33.0); }
fn spread_x(i, n, wide) { (i - (n - 1) / 2.0) * wide }
// Where somebody stands in a battle, as [x, height, z]
fn foe_gap(many) { if many > 3 { 1.88 } else if many > 2 { 2.0 } else { 2.3 } }
fn place_of(at) {
    let n = parse_int(at.sub_string(1));
    if at.starts_with("f") {
        let many = this.b.foes.len();
        n = min(n, many - 1);
        let off = n - (many - 1) / 2.0;
        return [off * foe_gap(many), this.b.foes[n].size, if this.b.foes[n].boss { -2.5 } else { -2.0 + abs(off) * 0.25 }];
    }
    let off = n - (this.b.crew.len() - 1) / 2.0;
    [off * 1.42, 1.0, 2.3 - abs(off) * 0.12]
}

fn battle_spots() {
    let all = [];
    if this.b.phase == "won" || this.b.phase == "lost" { return if this.b.wait > 0.6 { card_spots([["on", "Go On"]]) } else { [] }; }
    if this.looking { return [#{ id: "seen", x: 0.0, y: 0.0, w: 1.0, h: 1.6, label: "Back to the battle" }]; }
    if !this.battle_ready() { return []; }
    this.look_battle();
    for j in this.up_foes() { let p = this.place_of("f" + j); let s = on_screen(p[0], p[1] * 0.5, p[2]); if s != () { let f = this.b.foes[j]; let w = if this.b.foes.len() > 3 { 0.225 } else { 0.24 }; all.push(#{ id: "f" + j, x: s.x - w / 2.0, y: s.y - 0.13, w: w, h: 0.26, label: content("foe " + f.k).name + ", " + counted(f.hp, "heart") + ", " + f.glum + " gloom, " + this.plan_says(f) }); } }
    for i in 0..this.b.crew.len() { let p = this.place_of("g" + i); let s = on_screen(p[0], 0.4, p[2]); if s != () { let c = this.b.crew[i]; all.push(#{ id: "g" + i, x: s.x - 0.105, y: s.y - 0.09, w: 0.21, h: 0.22, label: content("goo " + c.k).name + ", " + c.hp + " of " + c.most + " hearts" + if (this.b.losses[i] ?? 0) > 0 { ", about to lose " + this.b.losses[i] } else { "" } }); } }
    if this.b.together == true {
        all.push(#{ id: "splat", x: 0.03, y: 1.3, w: 0.46, h: 0.17, label: "Big Splat" }); all.push(#{ id: "hug", x: 0.51, y: 1.3, w: 0.46, h: 0.17, label: "Big Hug" });
    } else {
        let sk = this.skills_now(this.b.pick);
        for s in 0..sk.len() { all.push(#{ id: "s" + s, x: 0.03 + s * 0.2375, y: 1.3, w: 0.2275, h: 0.17, label: sk[s].name + (if sk[s].cost > 0 { ", " + counted(sk[s].cost, "drop") } else { "" }) + if this.can_do(this.b.pick, s, sk[s]) { "" } else { ", not now" } }); }
    }
    if this.can_join() { all.push(#{ id: "together", x: 0.03, y: 1.49, w: 0.46, h: 0.085, label: if this.b.together == true { "Never mind" } else { "Stick together" } }); }
    all.push(#{ id: "end", x: 0.69, y: 1.49, w: 0.28, h: 0.085, label: "End turn" });
    all.push(#{ id: "look", x: 0.85, y: 0.03, w: 0.12, h: 0.1, label: "Look at the foes" });
    if !this.b.boss && this.last_fight != "b" { all.push(#{ id: "away", x: 0.03, y: 0.03, w: 0.2, h: 0.08, label: "Slip away" }); }
    all
}
fn battle_spot(id) {
    switch id {
        "on" => { sound("tap"); this.after_battle(); }
        "seen" => this.looking = false,
        "look" => { this.looking = true; sound("tap"); }
        "end" => { sound("tap"); this.end_turn(); }
        "together" => { this.b.together = this.b.together != true; sound("tap"); }
        "splat" | "hug" => { this.join_up(id); }
        "away" => {
            sound("push");
            if this.b.tower { this.mode = "tower"; this.b = (); return; }
            this.b = (); this.mode = "walk"; this.still = 2.5;
            for i in 0..this.posts.len() { if this.posts[i].id == this.last_fight { this.posts[i].tired = 4.0; this.posts[i].seen = false; this.posts[i].x = this.posts[i].hx; this.posts[i].z = this.posts[i].hz; } }
            if this.trail.len() > 6 { let t = this.trail[min(this.trail.len() - 1, 9)]; this.x = t[0]; this.z = t[1]; this.trail = []; }
        }
        _ => if id.starts_with("s") { this.press_skill(parse_int(id.sub_string(1))); } else { this.press_someone(id); }
    }
}

fn spots() {
    if this.talking() { return talk_spots(); }
    switch this.mode {
        "walk" => {
            let all = [#{ id: "menu", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "Backpack" }];
            if this.near != () { all.push(#{ id: "use", x: 0.3, y: 1.36, w: 0.4, h: 0.15, label: this.near.says }); }
            if this.land == 1 && this.in_trick() { all.push(#{ id: "back", x: 0.7, y: 0.2, w: 0.27, h: 0.085, label: "Put the boulders back" }); }
            all
        }
        "battle" => this.battle_spots(),
        "menu" => this.menu_spots(),
        "stall" => { let all = shop_spots(this.stall_items(), 0.62, 0.42); all.push(#{ id: "leave", x: 0.25, y: 1.4, w: 0.5, h: 0.12, label: "Goodbye" }); all }
        "tower" => [#{ id: "climb", x: 0.25, y: 1.25, w: 0.5, h: 0.13, label: "Go in" }, #{ id: "team", x: 0.06, y: 1.4, w: 0.42, h: 0.12, label: "Choose friends" }, #{ id: "leave", x: 0.52, y: 1.4, w: 0.42, h: 0.12, label: "Back to the land" }],
        "card" => card_spots(this.home_buttons()),
        "down" => card_spots([["again", "Try Again"], ["easy", "Easier", "Try again, an easier way"], ["fire", "Rest", "Stay by the campfire"]]),
        _ => []
    }
}
fn home_buttons() { if this.land == 5 { [["tower", "The Tower"], ["stay", "Stay Here"]] } else { [["next", "To " + content("lands")[this.land + 1].name], ["stay", "Stay Here"]] } }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    switch this.mode {
        "battle" => this.battle_spot(id),
        "walk" => switch id { "menu" => this.open_menu(), "use" => this.use_near(), "back" => this.put_back(), _ => {} },
        "menu" => this.menu_spot(id),
        "stall" => {
            if id == "leave" { this.mode = "walk"; sound("tap"); return "keep"; }
            for it in this.stall_items() { if it.id == id && it.price != () && this.spend(it.price) { this.take("shop " + id); sound("find"); this.gain(if id == "jelly" { "jelly" } else { "charm " + id }); } }
        }
        "tower" => switch id { "climb" => this.climb(), "team" => { this.b = #{ tower: true }; this.mode = "menu"; this.tab = "goos"; sound("tap"); } "leave" => { this.mode = "walk"; this.b = (); sound("tap"); } _ => {} },
        "card" => { sound("tap"); switch id { "next" => this.walk_to(this.land + 1), "tower" => this.go_tower(), _ => { this.mode = "walk"; } } }
        "down" => {
            this.mode = "walk"; this.still = 1.5; sound("tap");
            if id == "easy" { let k = if this.last_fight == "" { "tower" } else { this.here(this.last_fight) }; this.ease[k] = min((this.ease[k] ?? 0) + 1, 4); this.say_so("They'll go easier on you."); }
            if id != "fire" { if this.last_fight == "b" || this.last_fight == "B" { this.after = ""; } this.meet_foes(this.last_fight); }
        }
        _ => {}
    }
    "keep"
}
fn go_tower() { this.mode = "tower"; this.b = (); this.tell("tower"); }
fn stall_items() {
    let all = [];
    for it in content("shops")[this.land] {
        let sold = this.has_taken("shop " + it[0]);
        all.push(if it[0] == "jelly" { #{ id: "jelly", name: "Heart Jelly", sign: "heart", color: "heart", price: if sold { () } else { it[1] } } } else { #{ id: it[0], name: content("charm " + it[0]).name, sign: "star", color: "gold", price: if sold { () } else { it[1] } } });
    }
    all
}

/* ---- The backpack ---- */

fn next_open() { let i = index_in(this.friends, this.open); this.open = this.friends[(i + 1) % this.friends.len()]; sound("tap"); }
fn menu_spots() {
    let all = [];
    let tabs = [["goos", "Friends"], ["places", "Places"], ["book", "Book"]];
    for i in 0..3 { all.push(#{ id: "tab " + tabs[i][0], x: 0.03 + i * 0.265, y: 0.03, w: 0.255, h: 0.1, label: tabs[i][1] }); }
    all.push(#{ id: "shut", x: 0.84, y: 0.03, w: 0.13, h: 0.1, label: "Close the backpack" });
    if this.tab == "goos" {
        let n = this.friends.len();
        for i in 0..n { all.push(#{ id: "open " + this.friends[i], x: 0.03 + i * 0.1345, y: 0.16, w: 0.13, h: 0.19, label: content("goo " + this.friends[i]).name + if this.crew.contains(this.friends[i]) { ", coming along" } else { ", resting" } }); }
        if this.open != "you" { all.push(#{ id: "crew", x: 0.6, y: 0.4, w: 0.36, h: 0.1, label: if this.crew.contains(this.open) { "Let them rest" } else if this.crew.len() < 4 { "Come along" } else { "Four is all that fit" } }); }
        let knows = this.knows[this.open];
        for i in 0..knows.len() { all.push(#{ id: "skill " + knows[i], x: 0.03, y: 0.665 + i * 0.14, w: 0.94, h: 0.132, label: content("skill " + knows[i]).name + if this.set[this.open].contains(knows[i]) { ", chosen" } else { "" } }); }
        for i in 0..this.charms.len() { all.push(#{ id: "charm " + this.charms[i], x: 0.03 + (i % 4) * 0.2375, y: 1.27 + (i / 4) * 0.103, w: 0.2275, h: 0.096, label: content("charm " + this.charms[i]).name + ". " + content("charm " + this.charms[i]).about }); }
    }
    if this.tab == "places" {
        let lands = content("lands");
        for n in 0..this.reached + 1 { all.push(#{ id: "go " + n, x: 0.05, y: 0.18 + n * 0.165, w: 0.62, h: 0.15, label: "To " + lands[n].town }); if this.fires_of(n).len() > 1 { all.push(#{ id: "far " + n, x: 0.69, y: 0.18 + n * 0.165, w: 0.26, h: 0.15, label: "To the far campfire in " + lands[n].name }); } }
        if this.healed[5] { all.push(#{ id: "tower", x: 0.05, y: 1.2, w: 0.9, h: 0.15, label: "To the tower" }); }
        all.push(#{ id: "quick", x: 0.05, y: 1.42, w: 0.9, h: 0.12, label: "Quick battles, " + if this.quick { "on" } else { "off" } });
    }
    all
}
fn menu_spot(id) {
    let p = id.split(" ");
    sound("tap");
    switch p[0] {
        "tab" => this.tab = p[1],
        "shut" => this.leave_screen(),
        "open" => this.open = p[1],
        "crew" => {
            let i = index_in(this.crew, this.open);
            if i > 0 { this.crew.remove(i); } else if this.crew.len() < 4 { this.crew.push(this.open); } else { this.say_so("Four is all that fit. Let somebody rest first."); }
        }
        "skill" => {
            let set = this.set[this.open];
            let i = index_in(set, p[1]);
            // (The one chosen longest ago makes room)
            if i < 0 { set.push(p[1]); if set.len() > 2 { set.remove(0); } this.set[this.open] = set; }
        }
        "charm" => {
            if this.wear[this.open] == p[1] { this.wear[this.open] = ""; }
            else { for k in this.friends { if this.wear[k] == p[1] { this.wear[k] = ""; } } this.wear[this.open] = p[1]; let c = content("charm " + p[1]); this.say_so(c.name + ": " + c.about); }
        }
        "go" => { let n = parse_int(p[1]); let f = this.fires_of(n); this.b = (); if f.len() > 0 { this.enter_land(n); this.wake_at(n, f[index_of_low(f)]); } else { this.enter_land(n); this.mode = "walk"; } this.tell("in"); }
        "far" => { let n = parse_int(p[1]); let f = this.fires_of(n); this.b = (); this.enter_land(n); this.wake_at(n, f[1 - index_of_low(f)]); }
        "tower" => this.go_tower(),
        "quick" => this.quick = !this.quick,
        _ => {}
    }
}
// Which of a land's fires is in the town: the one further down
fn index_of_low(f) { if f.len() > 1 && parse_int(f[1]) > parse_int(f[0]) { 1 } else { 0 } }

/* ---- How the lands look ---- */

fn style(n) {
    switch n {
        0 => #{ ground: "grass", look: "grass", path: "path1", bed: "sand", sky: "sky1", low: "low1", wall: "wall1", roof: "roof1", tree: "leaves", tree2: "leaves2" },
        1 => #{ ground: "canyon", look: "sand", path: "path2", bed: "sand", sky: "sky2", low: "low2", wall: "wall2", roof: "roof2", tree: "fall", tree2: "fall2" },
        2 => #{ ground: "shore", look: "sand", path: "path3", bed: "wood", sky: "sky3", low: "low3", wall: "wall3", roof: "roof3", tree: "reeds", tree2: "leaves2" },
        3 => #{ ground: "flats", look: "grass", path: "path4", bed: "sand", sky: "sky4", low: "low4", wall: "wall4", roof: "roof4", tree: "cactus", tree2: "leaves2" },
        4 => #{ ground: "bloom", look: "grass", path: "path5", bed: "sand", sky: "sky5", low: "low5", wall: "wall5", roof: "roof5", tree: "petals", tree2: "petals2" },
        _ => #{ ground: "night", look: "grass", path: "path6", bed: "stone", sky: "sky6", low: "low6", wall: "wall6", roof: "roof6", tree: "pines", tree2: "pines2" }
    }
}

// What stands on a square that can't be passed. Where somebody can walk right behind it, it's low, so it never hides them.
fn stand(n, x, z, low) {
    let k = x * 31 + z * 17;
    let a = luck(k); let b = luck(k + 5);
    let s = style(n);
    let color = if b < 0.4 { s.tree2 } else { s.tree };
    if low {
        switch n {
            1 => { solid_ball(#{ x: x, y: 0.12, z: z, w: 1.05, h: 0.75 + a * 0.2, d: 0.95, color: if b < 0.5 { "canyon2" } else { "fall2" }, look: "rock" }); if b > 0.6 { solid_ball(#{ x: x + 0.3, y: 0.15, z: z + 0.35, size: 0.4, color: "fall", look: "grass" }); } }
            2 => { solid_ball(#{ x: x, y: 0.1, z: z, w: 1.05, h: 0.65 + a * 0.2, d: 0.95, color: "rock3", look: "rock" }); for i in 0..3 { solid_stalk(#{ x: x - 0.3 + i * 0.3, y: 0, z: z + 0.3, w: 0.1, h: 0.5 + a * 0.3, top: 0.2, lean_x: (i - 1) * 0.15, color: "reeds" }); } }
            3 => { for i in 0..3 { solid_ball(#{ x: x - 0.3 + i * 0.3, y: 0.22, z: z + (i % 2) * 0.2, w: 0.42, h: 0.55 + luck(k + i) * 0.2, color: if i == 1 { "cactus" } else { "leaves2" }, look: "plain" }); solid_ball(#{ x: x - 0.3 + i * 0.3, y: 0.52, z: z + (i % 2) * 0.2 + 0.1, size: 0.14, color: "roof5" }); } }
            _ => { solid_ball(#{ x: x, y: 0.2, z: z, w: 1.12, h: 0.85 + a * 0.15, d: 1.0, color: color, look: "grass" }); for i in 0..3 { solid_ball(#{ x: x - 0.28 + i * 0.27, y: 0.42 + (i % 2) * 0.13, z: z + 0.42, size: 0.12, color: ["heart", "", "", "", "light", "crystal"][n], look: if n == 5 { "glow" } else { "plain" } }); } }
        }
        return;
    }
    switch n {
        1 => if a < 0.45 { solid_tree(#{ x: x, y: 0, z: z, w: 1.35, h: 1.9 + b * 0.4, color: color, trunk: "trunk", seed: k }); } else { let h = 1.1 + b * 1.1; solid_can(#{ x: x, y: h / 2.0 - 0.05, z: z, w: 1.25, h: h, top: 0.8, round: 0.16, color: "canyon2", look: "rock" }); solid_can(#{ x: x, y: h * 0.62, z: z, w: 1.24, h: 0.16, color: "fall2", look: "rock" }); }
        2 => if a < 0.3 { solid_tree(#{ x: x, y: 0, z: z, w: 1.2, h: 1.7, color: color, trunk: "trunk", seed: k, roll: 8 }); } else { solid_ball(#{ x: x, y: 0.3, z: z, w: 1.35, h: 1.3 + b * 0.7, d: 1.2, color: "rock3", look: "rock" }); }
        3 => if a < 0.4 { let h = 1.2 + b * 0.6; solid_can(#{ x: x, y: h / 2.0, z: z, w: 0.5, h: h, top: 0.9, round: 0.22, color: "cactus" }); for q in [-1, 1] { solid_can(#{ x: x + q * 0.34, y: h * (0.55 + q * 0.08), z: z, w: 0.26, h: 0.5, round: 0.12, color: "cactus" }); solid_can(#{ x: x + q * 0.22, y: h * (0.42 + q * 0.08), z: z, w: 0.2, h: 0.3, roll: 90, color: "cactus" }); } solid_ball(#{ x: x, y: h, z: z, w: 0.3, h: 0.2, color: "petals" }); } else { let h = 1.0 + b * 0.8; solid_block(#{ x: x, y: h / 2.0 - 0.04, z: z, w: 1.08, h: h, d: 1.08, round: 0.14, color: "sandrock", look: "stone", turn: a * 14.0 - 7.0 }); }
        5 => if a < 0.62 { solid_tree(#{ x: x, y: 0, z: z, w: 1.3, h: 2.1 + b * 0.6, color: color, trunk: "trunk", seed: k, kind: "pine" }); } else { solid_ball(#{ x: x, y: 0.1, z: z, w: 1.15, h: 0.7, color: "marble", look: "rock" }); for i in 0..3 { solid_can(#{ x: x - 0.25 + i * 0.25, y: 0.55 + luck(k + i) * 0.3, z: z, w: 0.26, h: 0.9 + luck(k + i) * 0.6, top: 0.1, roll: (1 - i) * 16, sides: 6, color: "crystal", look: "glow" }); } }
        _ => if a < 0.55 { solid_tree(#{ x: x, y: 0, z: z, w: 1.5, h: 1.95 + b * 0.5, color: color, trunk: "trunk", seed: k }); }
            else { solid_ball(#{ x: x, y: 0.35, z: z, w: 1.4, h: 1.3 + b * 0.4, d: 1.2, color: color, look: "grass" }); solid_ball(#{ x: x + 0.35, y: 0.25, z: z + 0.3, w: 0.85, h: 0.8, d: 0.8, color: if b < 0.4 { s.tree } else { s.tree2 }, look: "grass" }); }
    }
}

// A wall of the place with a trick
// A way through Backstage: a deep frame, a door that stands open, and a short hall with a carpet and a light at its end
fn build_way(color) {
    for s in [-1, 1] { solid_block(#{ x: s * 0.44, y: 0.6, z: 0.0, w: 0.14, h: 1.24, d: 1.02, round: 0.03, color: "wall5" }); }
    solid_block(#{ x: 0, y: 1.4, z: 0.08, w: 1.02, h: 0.42, d: 0.86, round: 0.05, color: color });
    solid_block(#{ x: 0, y: 0.6, z: -0.46, w: 0.8, h: 1.24, d: 0.08, color: mix(color, "ink", 0.6) });
    solid_block(#{ x: 0, y: 0.03, z: 0.0, w: 0.76, h: 0.05, d: 0.96, color: "path5" }); solid_block(#{ x: 0, y: 0.05, z: 0.04, w: 0.44, h: 0.04, d: 0.96, color: color });
    solid_block(#{ x: 0, y: 0.5, z: -0.4, w: 0.46, h: 0.86, d: 0.04, round: 0.02, color: "glow", look: "glow" }); solid_can(#{ x: 0, y: 0.93, z: -0.4, w: 0.46, h: 0.04, tilt: 90, color: "glow", look: "glow" });
    solid_block(#{ x: -0.43, y: 0.6, z: 0.86, w: 0.07, h: 1.14, d: 0.72, round: 0.03, color: color }); solid_ball(#{ x: -0.37, y: 0.56, z: 1.1, size: 0.1, color: "gold" });
}
fn draw_gate(n, c, x, z, open) {
    let color = if c == "g" { "gold" } else { "roof" + (n + 1) }; let mx = x + 0.5; let mz = z + 0.5;
    if model("gate posts" + n + c) { for q in [-0.62, 0.62] { solid_can(#{ x: q, y: 0.75, z: 0, w: 0.36, h: 1.6, round: 0.08, color: "wall" + (n + 1), look: "stone" }); solid_ball(#{ x: q, y: 1.62, z: 0, size: 0.4, color: color }); } end_model(); }
    solid_model("gate posts" + n + c, #{ x: mx, y: 0, z: mz });
    if model("gate half" + n + c) { for i in 0..2 { solid_can(#{ x: 0.12 + i * 0.24, y: 0.62, z: 0, w: 0.1, h: 1.2, color: color }); } for y in [0.3, 1.0] { solid_block(#{ x: 0.24, y: y, z: 0, w: 0.48, h: 0.1, d: 0.12, color: color }); } end_model(); }
    let turn = glide("gate" + n + " " + z, if open { 72.0 } else { 0.0 });
    solid_model("gate half" + n + c, #{ x: mx - 0.48, y: 0, z: mz, turn: turn }); solid_model("gate half" + n + c, #{ x: mx + 0.48, y: 0, z: mz, turn: 180.0 - turn });
}
fn trick_wall(n, x, z, tall, long) {
    let k = x * 31 + z * 17;
    let b = luck(k);
    switch n {
        0 => { solid_block(#{ x: x, y: 0.4 * tall, z: z, w: long * 1.0, h: 0.85 * tall, d: 1.0, round: 0.06, color: "hedge", look: "grass" }); if b < 0.16 && tall == 1.0 { solid_ball(#{ x: x, y: 0.95, z: z, w: 0.5, h: 0.45, color: "leaves2", look: "grass" }); } }
        1 => { solid_block(#{ x: x, y: 0.42 * tall, z: z, w: long + 0.02, h: (0.95 + b * 0.4) * tall, d: 1.02, round: 0.12, color: "canyon2", look: "rock" }); }
        2 => { solid_ball(#{ x: x, y: 0.12, z: z, w: 1.12, h: (1.0 + b * 0.4) * tall, d: 1.05, color: "rock3", look: "rock" }); }
        3 => { solid_block(#{ x: x, y: 0.4 * tall, z: z, w: long * 1.0, h: 0.9 * tall, d: 1.0, round: 0.05, color: "sandrock", look: "stone" }); if b < 0.2 && tall == 1.0 { solid_ball(#{ x: x, y: 0.98, z: z, size: 0.4, color: "gold" }); } }
        4 => { solid_block(#{ x: x, y: 0.45 * tall, z: z, w: long * 1.0, h: 1.0 * tall, d: 1.0, round: 0.03, color: "wall5" }); solid_block(#{ x: x, y: 0.96 * tall, z: z, w: long + 0.04, h: 0.08, d: 1.04, color: "gold" }); solid_block(#{ x: x, y: 0.42 * tall, z: z + 0.5, w: 0.34, h: 0.8 * tall, d: 0.1, round: 0.05, color: "roof5" }); }
        _ => { solid_block(#{ x: x, y: 0.4 * tall, z: z, w: long * 1.0, h: 1.0 * tall, d: 1.0, round: 0.04, color: "marble", look: "stone" }); if b < 0.18 && tall == 1.0 { solid_ball(#{ x: x, y: 1.05, z: z, size: 0.3, color: "crystal", look: "glow" }); } }
    }
}

fn house(n, x, z) {
    let s = style(n);
    let k = luck(x * 3 + z * 7);
    let roof = if k < 0.5 { s.roof } else { mix(s.roof, "light", 0.25) };
    solid_block(#{ x: x, y: 0.62, z: z, w: 2.6, h: 1.4, d: 1.7, round: 0.3, color: s.wall });
    solid_ball(#{ x: x, y: 1.28, z: z, w: 3.25, h: 1.5, d: 2.5, color: roof });
    solid_ball(#{ x: x, y: 1.2, z: z, w: 3.4, h: 0.4, d: 2.65, color: mix(roof, "ink", 0.18) });
    solid_can(#{ x: x + 0.85, y: 2.0, z: z - 0.2, w: 0.36, h: 0.7, top: 0.85, color: s.wall, look: "stone" });
    solid_block(#{ x: x - 0.1, y: 0.42, z: z + 0.83, w: 0.62, h: 0.86, d: 0.12, round: 0.25, color: "trunk", look: "wood" });
    solid_ball(#{ x: x + 0.1, y: 0.42, z: z + 0.93, size: 0.09, color: "gold" });
    for q in [-0.88, 0.75] { solid_can(#{ x: x + q, y: 0.72, z: z + 0.83, w: 0.5, h: 0.1, tilt: 90, color: "light" }); solid_can(#{ x: x + q, y: 0.72, z: z + 0.86, w: 0.38, h: 0.1, tilt: 90, color: "glow", look: "glow" }); }
    if n == 4 || n == 0 { for i in 0..5 { solid_ball(#{ x: x - 1.2 + i * 0.6, y: 0.1, z: z + 0.98, size: 0.26, color: if i % 2 == 0 { "petals" } else { "gold" } }); } }
}

// What the town is proud of, in the middle of its square
fn landmark(n, x, z) {
    solid_can(#{ x: x, y: 0.12, z: z, w: 2.3, h: 0.3, round: 0.08, color: "wall" + (n + 1), look: "stone" });
    switch n {
        0 => { solid_can(#{ x: x, y: 0.55, z: z, w: 0.7, h: 0.7, color: "trunk", look: "wood" }); solid_block(#{ x: x, y: 1.35, z: z, w: 1.1, h: 1.1, d: 1.1, round: 0.1, color: "leaves2", look: "grass" }); solid_can(#{ x: x, y: 2.0, z: z, w: 0.7, h: 0.4, color: "ink" }); solid_can(#{ x: x, y: 1.85, z: z, w: 1.05, h: 0.08, color: "ink" }); }
        1 => { solid_ball(#{ x: x, y: 0.95, z: z, w: 1.7, h: 1.4, color: "canyon" }); solid_can(#{ x: x, y: 1.62, z: z, w: 0.9, h: 0.16, color: "roof2" }); solid_ball(#{ x: x, y: 1.8, z: z, size: 0.28, color: "gold" }); solid_can(#{ x: x + 1.0, y: 1.1, z: z, w: 0.3, h: 0.9, top: 0.7, roll: 48, color: "canyon" }); solid_ball(#{ x: x + 1.35, y: 1.9, z: z, w: 0.4, h: 0.34, color: fade("light", 0.6) }); }
        2 => { solid_can(#{ x: x, y: 1.1, z: z, w: 0.95, h: 1.9, top: 0.7, color: "light" }); for i in 0..2 { solid_can(#{ x: x, y: 0.75 + i * 0.75, z: z, w: 0.96 - i * 0.12, h: 0.32, top: 0.95, color: "roof1" }); } solid_can(#{ x: x, y: 2.2, z: z, w: 0.6, h: 0.35, color: "glow", look: "glow" }); solid_can(#{ x: x, y: 2.5, z: z, w: 0.85, h: 0.35, top: 0.1, color: "roof3" }); }
        3 => { solid_can(#{ x: x, y: 0.4, z: z, w: 1.7, h: 0.3, color: "light" }); solid_block(#{ x: x, y: 0.95, z: z, w: 0.14, h: 1.1, d: 0.9, tilt: 24, color: "gold" }); for i in 0..8 { let a = i * 0.785; solid_ball(#{ x: x + sin(a) * 0.68, y: 0.58, z: z + cos(a) * 0.68, size: 0.15, color: "roof4" }); } }
        4 => { solid_can(#{ x: x, y: 0.9, z: z, w: 0.18, h: 1.3, color: "leaves" }); for i in 0..7 { let a = i * 0.9; solid_ball(#{ x: x + sin(a) * (0.12 + i * 0.05), y: 1.75 - i * 0.05, z: z + cos(a) * (0.12 + i * 0.05), w: 0.75, h: 0.55, d: 0.75, color: if i % 2 == 0 { "roof5" } else { "petals" } }); } for q in [-1, 1] { solid_ball(#{ x: x + q * 0.35, y: 0.8, z: z, w: 0.55, h: 0.18, d: 0.3, roll: q * 25, color: "leaves2" }); } }
        _ => { solid_can(#{ x: x, y: 1.0, z: z, w: 0.22, h: 1.6, color: "roof6" }); solid_ball(#{ x: x, y: 2.1, z: z, size: 0.95, color: "glow", look: "glow" }); solid_ball(#{ x: x + 0.28, y: 2.2, z: z + 0.28, size: 0.72, color: "roof6" }); }
    }
}

// The ground of a land: its path, and its water with a beach all around
fn make_ground(n) {
    let rows = content("map" + n).rows;
    let s = style(n);
    let parts = [];
    for z in 0..rows.len() {
        let from = -1;
        for x in 0..22 {
            let c = if x < 21 { rows[z].sub_string(x, 1) } else { "." };
            let wet = c == "~" || c == "=";
            if wet && from < 0 { from = x; }
            if !wet && from >= 0 { let w = x - from; parts.push(#{ x: (from + x) / 2.0, z: z + 0.5, w: w + 0.5, d: 1.5, h: -0.75, soft: 0.5 / w, square: true, ragged: 0.03, kind: "bed", paint: 0.1 }); from = -1; }
            if c == "," || c == "S" { parts.push(#{ x: x + 0.5, z: z + 0.5, w: 2.3, d: 2.3, kind: "path", ragged: 0.12 }); }
        }
    }
    // (A pale floor in the place with a trick, so its walls stand out while all is gray)
    parts.insert(0, #{ x: 10.5, z: 13.5, w: 21.6, d: 13.4, square: true, kind: "path", ragged: 0.0, paint: 0.01, soft: 0.05 });
    land("ground" + n, 1, #{ wide: 21, deep: 55, step: 0.25, base: 0, seed: n + 1, parts: parts, kinds: [#{ name: "ground", color: s.ground, cliff: s.path, look: s.look }, #{ name: "path", color: s.path, cliff: s.path, look: if s.bed == "stone" { "rock" } else { "sand" } }, #{ name: "bed", color: s.path, cliff: s.path, look: "sand" }] });
}

// Eight rows of a land, made into one thing the first time they're seen
fn make_part(n, part) {
    let rows = content("map" + n).rows;
    let s = style(n);
    let top = 7; let end = 20;
    let get = |r, c| { if r < 0 || r >= rows.len() || c < 0 || c > 20 { "#" } else { rows[r].sub_string(c, 1) } };
    for z in part * 8..min(part * 8 + 8, rows.len()) {
        let inside = z >= top && z < end;
        for x in 0..21 {
            let c = get.call(z, x);
            let mx = x + 0.5; let mz = z + 0.5;
            let k = luck(x * 13 + z * 29);
            switch c {
                "#" => if inside && x > 0 && x < 20 && !(n == 1 && (x < 4 || x > 16)) { 
                    // (As long as it goes on at one height, in one piece. The bay's rocks are round, so they stay one by one)
                    let high = |q| get.call(z, q) == "#" && q > 0 && q < 20 && !(n == 1 && (q < 4 || q > 16));
                    let tall = get.call(z - 1, x) == "#";
                    if n == 2 { trick_wall(n, mx, mz, if tall { 1.0 } else { 0.62 }, 1); }
                    else if !(high.call(x - 1) && (get.call(z - 1, x - 1) == "#") == tall) {
                        let long = 1;
                        while high.call(x + long) && (get.call(z - 1, x + long) == "#") == tall { long += 1; }
                        trick_wall(n, x + long / 2.0, mz, if tall { 1.0 } else { 0.62 }, long);
                    }
                } else {
                    let behind = get.call(z - 1, x);
                    stand(n, mx, mz, behind != "#" && behind != "H" && behind != "~");
                }
                "~" => {
                    for side in [[-1, 0], [1, 0], [0, -1], [0, 1]] { let q = get.call(z + side[1], x + side[0]); if q != "~" && q != "=" && q != "#" && luck(x * 7 + z * 3 + side[0]) < 0.4 { for i in 0..2 { let along = (i - 0.5) * 0.5; solid_ball(#{ x: mx + side[0] * 0.5 + side[1] * along, y: -0.03, z: mz + side[1] * 0.5 + side[0] * along, w: 0.4, h: 0.24 + luck(x + z * 3 + i) * 0.1, color: if n == 2 { "rock3" } else { "rock" }, look: "rock" }); } } }
                    if k < 0.12 && n != 2 { solid_can(#{ x: mx, y: -0.1, z: mz, w: 0.5, h: 0.03, color: "leaves2" }); solid_ball(#{ x: mx, y: -0.04, z: mz, w: 0.22, h: 0.16, color: "petals" }); }
                }
                "=" => for i in 0..3 { solid_block(#{ x: mx, y: 0.05, z: z + 0.17 + i * 0.333, w: 1.02, h: 0.1, d: 0.29, round: 0.03, color: "trunk", look: "wood" }); }
                "H" => if get.call(z - 1, x) != "H" && get.call(z, x - 1) != "H" { house(n, x + 1.5, z + 1.1); }
                "T" => if get.call(z - 1, x) != "T" && get.call(z, x - 1) != "T" { landmark(n, x + 1.0, z + 1.0); }
                "f" => for i in 0..4 { let a = i * 1.57 + k * 6.0; let r = 0.12 + luck(i + x) * 0.3; solid_stalk(#{ x: mx + sin(a) * r, y: 0, z: mz + cos(a) * r, w: 0.03, h: 0.26, color: "leaves" }); solid_ball(#{ x: mx + sin(a) * r, y: 0.3, z: mz + cos(a) * r, w: 0.2, h: 0.13, color: [["petals", "gold", "light"], ["fall2", "heart", "light"], ["light", "sky3", "petals"], ["roof5", "light", "fall"], ["light", "roof5", "gold"], ["crystal", "glow", "light"]][n][i % 3], look: if n == 5 { "glow" } else { "plain" } }); },
                "." => {
                    if inside {
                        if n == 5 { solid_block(#{ x: mx, y: 0.0, z: mz, w: 0.98, h: 0.12, d: 0.98, round: 0.03, color: "marble", look: "stone" }); }
                        else if n == 4 { solid_block(#{ x: mx, y: 0.0, z: mz, w: 1.0, h: 0.05, d: 1.0, color: if (x + z) % 2 == 0 { "petals2" } else { "light" } }); }
                        else if n == 2 { solid_can(#{ x: mx, y: 0.02, z: mz, w: 1.15, h: 0.12, round: 0.05, color: "shore", look: "sand" }); }
                        else if n == 3 { solid_block(#{ x: mx, y: -0.01, z: mz, w: 0.97, h: 0.05, d: 0.97, round: 0.02, color: if (x + z) % 2 == 0 { "path4" } else { "sandrock" }, look: "stone" }); }
                    } else if k < 0.16 {
                        if n == 1 || n == 2 { solid_ball(#{ x: mx + 0.2, y: 0.02, z: mz, w: 0.24, h: 0.16, color: if n == 1 { "canyon2" } else { "light" }, look: "rock" }); if n == 2 { solid_stalk(#{ x: mx - 0.2, y: 0, z: mz, w: 0.07, h: 0.4, top: 0.2, lean_x: 0.12, color: "reeds" }); } }
                        else { for i in 0..3 { solid_ball(#{ x: mx - 0.25 + i * 0.22, y: 0.12, z: mz + luck(i + z) * 0.4 - 0.2, w: 0.13, h: 0.1, color: [["light", "gold", "petals"], [], [], ["roof5", "light", "light"], ["roof5", "light", "gold"], ["crystal", "glow", "glow"]][n][i], look: if n == 5 { "glow" } else { "plain" } }); } }
                    }
                }
                "'" => { if k < 0.3 { for i in 0..3 { solid_stalk(#{ x: mx - 0.25 + i * 0.25, y: 0.0, z: mz, w: 0.16, h: 0.3, d: 0.05, top: 0.3, lean_x: 0.3 - i * 0.2, color: "reeds" }); } } }
                _ => {}
            }
            if inside && n == 4 && "D'.C".contains(c) == false && c != "#" { solid_block(#{ x: mx, y: 0.0, z: mz, w: 1.0, h: 0.05, d: 1.0, color: "light" }); }
            if inside && n == 5 && (c == "l" || c == "L") { solid_block(#{ x: mx, y: 0.0, z: mz, w: 0.98, h: 0.12, d: 0.98, round: 0.03, color: "marble", look: "stone" }); }
        }
    }
    if n == 2 && part >= 0 {
        // The slippery floor, all in one
        let a = max(part * 8, top + 1); let b = min(part * 8 + 8, end - 1);
        if a < b { solid_block(#{ x: 10.5, y: -0.01, z: (a + b) / 2.0, w: 16.0, h: 0.06, d: b - a, color: mix("reeds", "sea", 0.35), look: "jelly" }); }
    }
    if n == 5 { let a = max(part * 8, top + 1); let b = min(part * 8 + 8, end - 1); if a < b { solid_block(#{ x: 10.5, y: 0.0, z: (a + b) / 2.0, w: 18.0, h: 0.05, d: b - a, color: "#07051a" }); } }
}

/* ---- Drawing a land ---- */

fn look() {
    let x = limit(this.x, 4.4, 16.6);
    if this.mode == "heal" || (this.talking() && this.after == "home") {
        let t = if this.mode == "heal" { limit((this.heal - 1.6) / 5.6, 0.0, 1.0) } else { 0.0 };
        let on = t * t * (3.0 - 2.0 * t);
        let z = 5.0 + on * 43.0;
        let up = 8.6 + sin(on * 3.14) * 6.0;
        camera(10.5, up, z + 6.4 + sin(on * 3.14) * 2.0, 10.5, 0.2, z - 0.4, 46);
        return;
    }
    camera(x, 8.6, this.z + 6.2, x, 0.2, this.z - 0.5, 42);
}

fn gray_of(color, land) { if this.healed[land] { color } else { mix(color, "gray", 0.62) } }
fn draw_goo(k, x, z, size, turn, mood, y, name) {
    let g = content("goo " + k);
    let wears = #{};
    for w in g.wears { wears[w] = ""; }
    if k == "you" { wears.backpack = ""; }
    let c = this.charm_of(k);
    if c.wear != () { wears[c.wear] = c.color; }
    solid_goo(#{ name: name, x: x, y: y, z: z, w: size, h: size * (if k == "crumb" { 1.08 } else if k == "um" { 0.95 } else { 1.0 }), turn: turn, color: g.color, mood: mood, wears: wears, clear: if k == "um" { 1.0 } else { 0.7 } });
}

// A mark over what matters now, and a trail of light toward it
fn mark_goal() {
    let g = this.goal;
    if g == () { return; }
    let bob = wave(3.0, 0.0) * 0.1;
    if abs(g.z - this.z) < 16.0 {
        solid_can(#{ x: g.x, y: 1.75 + bob, z: g.z, w: 0.62, h: 0.5, top: 0.02, tilt: 180, color: "gold", look: "glow" });
        solid_can(#{ x: g.x, y: 2.15 + bob, z: g.z, w: 0.24, h: 0.4, color: "gold", look: "glow" });
    }
    let i = 0;
    for h in this.hints { let s = 0.2 - i * 0.022 + wave(4.0, -i * 0.9) * 0.03; solid_ball(#{ x: h[0], y: 0.14, z: h[1], w: s, h: s * 0.7, color: "gold", look: "glow" }); i += 1; }
}

fn draw_land() {
    let n = this.land;
    let s = style(n);
    this.look();
    sky(s.sky, s.low);
    haze(s.low, 19.0, 34.0);
    if n == 5 { sunlight(-0.4, 0.8, 0.5, if this.healed[5] { 0.62 } else { 0.45 }); }
    let mid = if this.mode == "heal" { 5.0 + limit((this.heal - 1.6) / 5.6, 0.0, 1.0) * 43.0 } else if this.talking() && this.after == "home" { 5.0 } else { this.z };
    // The ground, which reaches well past what can be walked on
    for b in [[-22.5, 27.5, 45, 145], [43.5, 27.5, 45, 145], [10.5, -22.5, 21, 45], [10.5, 77.5, 21, 45]] { solid_block(#{ x: b[0], y: -0.55, z: b[1], w: b[2], h: 1.1, d: b[3], color: s.ground, look: s.look }); }
    if new_land("ground" + n, 1) { make_ground(n); }
    solid_land("ground" + n);
    if n == 2 || n == 4 || n == 0 { solid_block(#{ x: 10.5, y: -0.24, z: 27.5, w: 20.9, h: 0.1, d: 54.9, color: fade(if n == 2 { "sea" } else { "water" }, 0.72), look: "water", flow: this.time }); }
    let far = if this.mode == "heal" { 17.0 } else { 15.0 };
    for part in max(((mid - far) / 8.0).floor().to_int(), 0)..min(((mid + 7.0) / 8.0).floor().to_int(), 6) + 1 {
        let name = "l" + n + " " + part;
        if model(name) { make_part(n, part); end_model(); }
        solid_model(name, #{ x: 0, y: 0, z: 0 });
    }
    // Trees past both sides and both ends, the same few again and again
    if model("edge" + n) { for i in 0..8 { stand(n, luck(i * 7 + n) * 1.6, i * 1.05, false); stand(n, 2.4 + luck(i * 3 + n) * 1.6, i * 1.05 + 0.5, false); } end_model(); }
    for i in max(((mid - far) / 8.4).floor().to_int(), -1)..((mid + 7.0) / 8.4).floor().to_int() + 1 { solid_model("edge" + n, #{ x: -4.4, y: 0, z: i * 8.4 }); solid_model("edge" + n, #{ x: 21.4, y: 0, z: i * 8.4 }); }
    this.draw_colors(mid);
    this.draw_things(max((mid - far).floor().to_int(), 0), min((mid + 6.0).floor().to_int(), this.rows.len()));
    this.draw_folk(mid);
    if this.mode == "heal" { this.draw_jar(); return; }
    this.mark_goal();
    this.draw_you();
}

// All gray but around you, the fires you lit, and where friends keep theirs. When the jar is open, the color goes out from it.
fn draw_colors(mid) {
    let n = this.land;
    if this.healed[n] { return; }
    let spots = [];
    let p = heal_place();
    if this.mode == "heal" {
        if this.heal > 1.0 { let t = this.heal - 1.0; spots.push([p[0], p[1], 0.6 + t * t * 1.5 + t * 1.2]); }
        color_in(spots, #{ x: 10.5, z: 27.5, wide: 76, gray: "#9aa0ad" });
        return;
    }
    spots.push([this.x, this.z, 2.2 + this.friends.len() * 0.12]);
    for f in this.folk { if f.l == "c" && abs(f.z - mid) < 16.0 { spots.push([f.x, f.z, 0.8]); } }
    for f in this.fires_of(n) { let z = parse_int(f); if abs(z - mid) < 18.0 { let x = index_in(this.rows[z], "F"); spots.push([x + 0.5, z + 0.5, 2.6 + wave(5.0, 0.0) * 0.05]); } }
    // (Moved a few squares at a time, so its edge doesn't crawl)
    color_in(spots, #{ x: 10.5, z: (mid / 3.0).round() * 3.0, wide: 48, gray: "#9aa0ad" });
}

fn draw_things(from, to) {
    let n = this.land;
    let pulse = wave(2.5, 0.0);
    let first = content("map" + n).rows;
    for z in from..to {
        let line = this.rows[z];
        // A gate between its posts: two halves that swing open, and stay so
        for c in ["G", "g"] { let x = first[z].index_of(c); if x >= 0 { draw_gate(n, c, x, z, line[x] != c); } }
        for x in 0..21 {
            let c = line[x];
            if c == "." || c == "#" || c == "," || c == "~" || c == "P" || c == "'" || c == "H" || c == "G" || c == "g" { continue; }
            let mx = x + 0.5; let mz = z + 0.5;
            switch c {
                "F" => {
                    let lit = this.lit.contains(this.here(z));
                    if model("fire") { for i in 0..7 { let a = i * 0.9; solid_ball(#{ x: sin(a) * 0.46, y: 0.06, z: cos(a) * 0.46, w: 0.3, h: 0.24, color: "rock", look: "rock" }); } for i in 0..3 { solid_can(#{ x: 0, y: 0.16, z: 0, w: 0.15, h: 0.8, tilt: 74, turn: i * 60, color: "trunk", look: "wood" }); } end_model(); }
                    solid_model("fire", #{ x: mx, y: 0, z: mz });
                    if lit { draw_flames(mx, 0.16, mz, 0.7); }
                }
                "C" | "O" => {
                    if model("chest") { draw_chest(0, 0, 0, 0.84, 0.0, "hero", "gold"); end_model(); }
                    if model("chest open") { draw_chest(0, 0, 0, 0.84, 0.9, "hero", "gold"); end_model(); }
                    solid_model(if c == "C" { "chest" } else { "chest open" }, #{ x: mx, y: 0, z: mz });
                    if c == "C" { solid_star(#{ x: mx, y: 1.05 + pulse * 0.05, z: mz, size: 0.24, d: 0.08, turn: this.time * 60.0, color: "gold", look: "glow" }); }
                }
                "*" => { for i in 0..3 { let a = i * 2.1 + this.time; solid_can(#{ x: mx + sin(a) * 0.2, y: 0.28 + wave(2.4, i) * 0.05, z: mz + cos(a) * 0.2, w: 0.3, h: 0.09, tilt: 78, turn: this.time * 80.0 + i * 50, round: 0.03, color: ["heart", "gold", "hero"][i] }); } }
                "i" => {
                    solid_can(#{ x: mx, y: 0.03, z: mz, w: 0.7 + pulse * 0.05, h: 0.03, color: fade("glow", 0.6), look: "jelly" });
                    let y = 0.45 + pulse * 0.06; let t = this.time * 50.0;
                    switch n {
                        0 => { solid_can(#{ x: mx, y: y, z: mz, w: 0.34, h: 0.2, tilt: 90, turn: t, color: "gold" }); solid_ball(#{ x: mx, y: y + 0.24, z: mz, size: 0.14, color: "heart" }); }
                        1 => { solid_block(#{ x: mx, y: y, z: mz, w: 0.6, h: 0.36, d: 0.3, round: 0.08, turn: t, color: "good" }); solid_ball(#{ x: mx, y: y + 0.24, z: mz, w: 0.2, h: 0.12, color: "gold" }); }
                        2 => { solid_can(#{ x: mx, y: y + 0.1, z: mz, w: 0.09, h: 1.0, roll: 24, color: "trunk", look: "wood", seed: 4 }); solid_ball(#{ x: mx - 0.24, y: y - 0.4, z: mz, w: 0.3, h: 0.44, d: 0.08, roll: 24, color: "trunk" }); }
                        3 => for i in 0..4 { solid_can(#{ x: mx, y: y - 0.15 + i * 0.12, z: mz, w: 0.36, h: 0.05, tilt: 10, turn: t, color: "gray" }); },
                        4 => { solid_block(#{ x: mx, y: y, z: mz, w: 0.44, h: 0.58, d: 0.04, turn: t, color: "light" }); solid_block(#{ x: mx, y: y + 0.08, z: mz, w: 0.32, h: 0.05, d: 0.06, turn: t, color: "ink" }); }
                        _ => { solid_ball(#{ x: mx, y: y - 0.1, z: mz, w: 0.6, h: 0.46, d: 0.5, turn: t, color: "light", look: "grass" }); solid_ball(#{ x: mx + sin(t * 0.01745) * 0.28, y: y + 0.05, z: mz + cos(t * 0.01745) * 0.28, size: 0.24, color: "ink" }); }
                    }
                }
                "p" => { solid_can(#{ x: mx, y: 0.04, z: mz, w: 0.82, h: 0.12, round: 0.04, color: "rock", look: "stone" }); solid_star(#{ x: mx, y: 0.12, z: mz, size: 0.5, d: 0.05, tilt: -90, color: "gold", look: "glow" }); }
                "A" | "V" => {
                    // A hedge that hums up and down, with flowers on one kind and berries on the other
                    let up = glide("hedge" + x + " " + z, if (c == "A") != this.flip { 1.0 } else { 0.0 });
                    solid_block(#{ x: mx, y: -0.36 + up * 0.76, z: mz, w: 0.94, h: 0.86, d: 0.94, round: 0.12, color: if c == "A" { "leaves2" } else { "reeds" }, look: "grass" });
                    for i in 0..4 { solid_ball(#{ x: mx - 0.27 + (i % 2) * 0.54, y: 0.06 + up * 0.8, z: mz - 0.27 + (i / 2) * 0.54, size: 0.2, color: if c == "A" { "petals" } else { "gold" } }); }
                }
                "o" => {
                    let dx = 0.0; let dz = 0.0; let part = 0.0;
                    if this.rolled != () && this.rolled[0] == x && this.rolled[1] == z { part = limit(1.0 - (this.time - this.rolled[4]) * 5.0, 0.0, 1.0); dx = -this.rolled[2] * part; dz = -this.rolled[3] * part; }
                    solid_ball(#{ x: mx + dx, y: 0.44, z: mz + dz, w: 0.94, h: 0.9, d: 0.94, tilt: dz * 90.0, roll: -dx * 90.0, seed: x + 3, color: "sandrock", look: "rock" });
                }
                "_" => { solid_block(#{ x: mx, y: 0.0, z: mz, w: 1.0, h: 0.02, d: 1.0, color: "#1a0f1c" }); }
                "s" => { solid_can(#{ x: mx, y: 0.4, z: mz, w: 0.7, h: 0.8, color: "wall4", look: "stone" }); solid_ball(#{ x: mx, y: 0.95, z: mz, size: 0.6 + pulse * 0.04, color: "glow", look: "glow" }); }
                "/" | "\\" => {
                    let turn = glide("mirror" + x + " " + z, if c == "/" { 45.0 } else { -45.0 });
                    solid_can(#{ x: mx, y: 0.1, z: mz, w: 0.76, h: 0.22, round: 0.05, color: "wall4", look: "stone" });
                    solid_block(#{ x: mx, y: 0.62, z: mz, w: 1.0, h: 0.86, d: 0.12, round: 0.05, turn: turn, color: "gold" });
                    solid_block(#{ x: mx, y: 0.62, z: mz, w: 0.84, h: 0.7, d: 0.15, round: 0.03, turn: turn, color: "jar" });
                }
                "x" => { let on = this.beam.len() > 0 && this.beam[this.beam.len() - 1] == [x, z]; for i in 0..3 { solid_can(#{ x: mx - 0.2 + i * 0.2, y: 0.45, z: mz, w: 0.34, h: 0.9 + (i % 2) * 0.4, top: 0.15, sides: 6, roll: (1 - i) * 14, color: if on { "glow" } else { "sky3" }, look: if on { "glow" } else { "jelly" } }); } }
                "D" => {
                    let k = 0;
                    let doors = content("map4").doors;
                    for i in 0..doors.len() { let d = doors[i]; if (d[0] == x && d[1] == z) || (d[2] == x && d[3] == z) { k = i; } }
                    if model("way " + k) { build_way(["heart", "hero", "gold", "good", "king", "fall", "reeds", "ink", "rock"][k]); end_model(); }
                    solid_model("way " + k, #{ x: mx, y: 0, z: mz });
                }
                "l" | "L" => {
                    solid_can(#{ x: mx, y: 0.4, z: mz, w: 0.2, h: 0.8, color: "roof6" }); solid_can(#{ x: mx, y: 0.08, z: mz, w: 0.6, h: 0.16, round: 0.04, color: "roof6" });
                    if c == "L" { solid_ball(#{ x: mx, y: 1.0, z: mz, w: 0.5, h: 0.56 + pulse * 0.03, color: "glow", look: "glow" }); solid_ball(#{ x: mx, y: 1.0, z: mz, size: 0.8 + pulse * 0.06, color: fade("glow", 0.25), look: "jelly" }); }
                    else { solid_ball(#{ x: mx, y: 1.0, z: mz, w: 0.5, h: 0.56, color: fade("jar", 0.4), look: "jelly" }); }
                    solid_can(#{ x: mx, y: 1.34, z: mz, w: 0.56, h: 0.2, top: 0.2, color: "roof6" });
                }
                ";" => solid_block(#{ x: mx, y: 0.0, z: mz, w: 0.94, h: 0.13, d: 0.94, round: 0.05, color: mix("crystal", "glow", 0.25 + wave(1.8, x + z) * 0.08) }),
                _ => {}
            }
        }
    }
    // The light, from mirror to mirror
    for i in 1..this.beam.len() {
        let a = this.beam[i - 1]; let b = this.beam[i];
        solid_block(#{ x: (a[0] + b[0]) / 2.0 + 0.5, y: 0.7, z: (a[1] + b[1]) / 2.0 + 0.5, w: max(abs(a[0] - b[0]), 0.1), h: 0.1, d: max(abs(a[1] - b[1]), 0.1), color: "glow", look: "glow" });
    }
}

fn draw_folk(mid) {
    let n = this.land;
    for f in this.folk {
        if abs(f.z - mid) > 17.0 { continue; }
        if f.l == "n" {
            solid_can(#{ x: f.x, y: 0.35, z: f.z, w: 0.14, h: 0.7, color: "trunk", look: "wood" });
            solid_block(#{ x: f.x, y: 0.85, z: f.z, w: 0.95, h: 0.55, d: 0.12, round: 0.08, color: "light" });
            for i in 0..3 { solid_block(#{ x: f.x, y: 1.0 - i * 0.14, z: f.z + 0.06, w: 0.6 - i * 0.12, h: 0.05, d: 0.03, color: "ink" }); }
            continue;
        }
        let near = distance(f.x, f.z, this.x, this.z) < 4.5;
        let turn = if near { limit(atan(this.x - f.x, this.z - f.z) * 57.3, -75.0, 75.0) } else { 0.0 };
        if f.l == "u" { solid_goo(#{ name: "nobody", x: f.x, y: 0.0, z: f.z, w: 0.8, h: 0.78, turn: turn, color: fade("light", 0.2), clear: 1.0, mood: "happy" }); continue; }
        if f.l == "B" {
            let d = content("foe " + content("groups")[n].B[0]);
            solid_goo(#{ name: "boss", x: f.x, y: 0, z: f.z, w: 1.7, h: 1.6, turn: turn, color: d.color, mood: "angry", eyes: d.eyes, wears: d.wears });
            // The color it keeps, in a jar beside it
            this.jar_at(f.x + 1.7, f.z - 0.3, 1.0);
            continue;
        }
        let p = content("people")[f.k];
        let friend = f.l == "b";
        let look_goo = if friend { content("goo " + f.k) } else { p };
        solid_goo(#{ name: "p" + f.l, x: f.x, y: 0, z: f.z, w: 0.86, h: 0.82, turn: turn, color: if friend { look_goo.color } else { this.gray_of(p.color, n) }, mood: if friend { p.mood ?? "worried" } else if this.healed[n] { "joy" } else { "worried" }, wears: look_goo.wears, clear: if f.k == "um" { 1.0 } else { 0.7 } });
        if f.l == "c" { solid_block(#{ x: f.x, y: 0.28, z: f.z + 0.62, w: 1.5, h: 0.5, d: 0.4, round: 0.06, color: "wall" + (n + 1) }); for i in 0..5 { solid_block(#{ x: f.x - 0.6 + i * 0.3, y: 1.42, z: f.z + 0.35, w: 0.3, h: 0.1, d: 0.95, tilt: 14, color: if i % 2 == 0 { "roof" + (n + 1) } else { "light" } }); } for q in [-0.72, 0.72] { solid_can(#{ x: f.x + q, y: 0.7, z: f.z + 0.72, w: 0.09, h: 1.35, color: "trunk" }); } solid_ball(#{ x: f.x - 0.4, y: 0.62, z: f.z + 0.62, size: 0.24, color: "heart" }); solid_ball(#{ x: f.x + 0.4, y: 0.6, z: f.z + 0.62, size: 0.2, color: "gold" }); }
        // Somebody with something to ask for
        if f.l == "d" && !this.has_taken("d") { solid_can(#{ x: f.x, y: 1.55 + wave(3.0, 1.0) * 0.05, z: f.z, w: 0.16, h: 0.36, top: 1.5, color: "hero", look: "glow" }); solid_ball(#{ x: f.x, y: 1.24 + wave(3.0, 1.0) * 0.05, z: f.z, size: 0.15, color: "hero", look: "glow" }); }
    }
    for p in this.posts {
        if abs(p.z - mid) > 16.0 { continue; }
        let kinds = content("groups")[n][p.id];
        for i in 0..kinds.len() {
            let d = content("foe " + kinds[i]);
            let dx = [0.0, -0.75, 0.75, 0.0][i]; let dz = [0.0, -0.55, -0.55, -1.0][i];
            solid_goo(#{ name: "f" + p.id + i, x: p.x + dx, y: if p.seen { abs(wave(9.0, i)) * 0.14 } else { 0.0 }, z: p.z + dz, w: 0.8 * d.size, h: 0.76 * d.size, turn: if p.seen { p.turn } else { wave(0.5, p.x + i) * 40.0 }, color: d.color, eyes: d.eyes, mood: if p.seen { "angry" } else { "sad" }, wears: d.wears });
        }
        if p.seen { solid_can(#{ x: p.x, y: 1.5, z: p.z, w: 0.15, h: 0.36, top: 1.5, color: "bad", look: "glow" }); solid_ball(#{ x: p.x, y: 1.2, z: p.z, size: 0.14, color: "bad", look: "glow" }); }
    }
}

fn jar_at(x, z, full) {
    let c = ["leaves2", "fall", "sea", "gold", "petals", "king"][this.land];
    solid_can(#{ x: x, y: 0.5, z: z, w: 0.72, h: 0.95 * full + 0.02, round: 0.12, color: c, look: "glow" });
    solid_can(#{ x: x, y: 0.55, z: z, w: 0.9, h: 1.15, round: 0.2, color: fade("jar", 0.4), look: "jelly" });
}
fn draw_jar() {
    let p = heal_place();
    let t = this.heal;
    let c = ["leaves2", "fall", "sea", "gold", "petals", "king"][this.land];
    let hop = max(sin(min(t, 1.0) * 3.14), 0.0);
    this.jar_at(p[0], p[1], max(1.0 - max(t - 1.0, 0.0) * 1.5, 0.0));
    solid_ball(#{ x: p[0] + min(t, 1.0) * 0.9, y: 1.2 + hop * 1.2 - max(t - 0.7, 0.0) * 1.0, z: p[1], w: 0.5, h: 0.35, color: "trunk" });
    if t > 1.0 {
        for i in 0..18 { let a = i * 0.349; let far = (t - 1.0) * (t - 1.0) * 3.0 + (t - 1.0) * 2.4; if far > 26.0 { break; } solid_ball(#{ x: p[0] + sin(a) * far, y: 0.3 + abs(sin(t * 5.0 + i)) * 0.7, z: p[1] + cos(a) * far, size: 0.42, color: c, look: "glow" }); }
    }
    let i = 0;
    for k in this.crew { this.draw_goo(k, p[0] - 1.8 + i * 1.2, p[1] + 2.0 + abs(i - 1.5) * 0.2, 0.85, 180.0 - (i - 1.5) * 20.0, "joy", abs(wave(6.0, i)) * 0.25, k); i += 1; }
}

fn draw_you() {
    let turn = atan(this.way[0], this.way[1]) * 57.3;
    let hop = if this.moving && this.slide == () { abs(sin(this.time * 10.0)) * 0.1 } else { 0.0 };
    this.draw_goo("you", this.x, this.z, 0.84, turn, if this.slide != () { "surprised" } else { "happy" }, hop, "you");
    if this.hand { solid_ball(#{ x: this.x, y: 1.25 + wave(2.0, 0.0) * 0.05, z: this.z, size: 0.42, color: "glow", look: "glow" }); }
    let i = 0;
    for k in this.crew {
        if k == "you" { continue; }
        i += 1;
        if this.trail.len() < i * 4 - 2 { continue; }
        let t = this.trail[min(i * 4 - 1, this.trail.len() - 1)];
        let ahead = this.trail[max(min(i * 4 - 1, this.trail.len() - 1) - 2, 0)];
        let far = distance(t[0], t[1], this.x, this.z);
        this.draw_goo(k, t[0], t[1], 0.76, if distance(t[0], t[1], ahead[0], ahead[1]) > 0.05 { atan(ahead[0] - t[0], ahead[1] - t[1]) * 57.3 } else { turn }, if k == "eddy" && this.at(t[0], t[1]) == "=" { "worried" } else { "happy" }, if this.moving { abs(sin(this.time * 10.0 - i)) * 0.1 } else { 0.0 }, k);
    }
}

fn draw_walk() {
    this.draw_land();
    this.look();
    // The signs on the doors
    if this.land == 4 { let doors = content("map4").doors; let signs = ["star", "moon", "heart", "leaf", "drop", "sun", "bolt", "gem", "flower"]; for i in 0..doors.len() { let d = doors[i]; for q in [[d[0], d[1]], [d[2], d[3]]] { if abs(q[1] - this.z) < 8.0 { let s = on_screen(q[0] + 0.5, 1.4, q[1] + 0.52); if s != () && s.y > 0.2 && s.y < 1.55 && s.x > 0.0 && s.x < 1.0 { plain_sign(signs[i % 9], s.x - 0.033, s.y - 0.033, 0.066, 0.066, "light"); } } } } }
    if this.mode == "heal" { if this.heal > 1.6 { let words = content("lands")[this.land].color + " is home again!"; text(words, 0.503, 0.224, 0.085, "#1d153890"); text(words, 0.5, 0.22, 0.085, "light"); } return; }
    if this.swap > 0.0 { plain_rect(-1.6, -0.6, 4.2, 2.8, fade("ink", min(this.swap * 2.6, 0.85))); }
    if this.talking() { return; }
    let l = content("lands")[this.land];
    badge(if this.in_trick() { l.place } else if this.z > 41.0 { l.town } else { l.name }, 0.03, 0.03, 0.5);
    coin_badge("" + this.coins, 0.55, 0.03, 0.26);
    rect(0.84, 0.03, 0.13, 0.13, 0.04, "button");
    this.draw_pack(0.857, 0.044, 0.096);
    if this.goal != () { rect(0.03, 0.128, 0.6, 0.066, 0.033, "shade"); sign("arrow", 0.045, 0.138, 0.046, 0.046, "gold", 90); text_left(this.goal.says, 0.105, 0.163, fits(this.goal.says, 0.51, 0.04), "light"); }
    if this.near != () { let b = spot_named(this.spots(), "use"); rect(b.x - 0.008, b.y - 0.008, b.w + 0.016, b.h + 0.016, 0.075, "light"); draw_button(b, this.near.says, "good", true); }
    if this.land == 1 && this.in_trick() { draw_button(spot_named(this.spots(), "back"), "Put back", "button", true); }
    if this.stick != () { this.draw_stick(); } else if this.time < 25.0 && this.land == 0 && this.near == () { draw_stick_hint(0.5, 1.32); hint("Slide to walk", 1.52); }
}
fn draw_pack(x, y, w) { rect(x + w * 0.16, y + w * 0.22, w * 0.68, w * 0.72, w * 0.2, "fall2"); frame(x + w * 0.34, y + w * 0.04, w * 0.32, w * 0.3, w * 0.12, w * 0.08, "fall2"); rect(x + w * 0.26, y + w * 0.55, w * 0.48, w * 0.3, w * 0.08, "canyon2"); plain_oval(x + w * 0.45, y + w * 0.6, w * 0.1, w * 0.1, "gold"); }

/* ---- Drawing a battle ---- */

fn plan_says(f) {
    let p = f.plan;
    if f.held { return "is tied up"; }
    let n = max(p.n - f.less, 0);
    switch p.kind {
        "hit" => "hits for " + n, "all" => "hits everybody for " + n, "stick" => "hits for " + n + " and holds on", "fluster" => "hits for " + n + " and flusters", "shell" => "grows a shell of " + n, "cover" => "gives every foe a shell of " + n,
        "mend" => "mends a friend by " + n, "sip" => "drinks " + n + " of your drops", "rouse" => "makes the others hit harder", "wash" => "wipes off all the paint", "gather" => "gathers itself for a big one", "call" => "calls for help", _ => "takes a nap"
    }
}
// The same as few words, with a sign and a color
fn plan_tag(f) {
    let p = f.plan;
    if f.held { return ["leaf", "Tied", "green"]; }
    let n = max(p.n - f.less, 0);
    if f.turned { return ["sun", "Turned " + n, "gold_dark"]; }
    switch p.kind {
        "hit" => ["bolt", (if p.big == true { "Big " } else { "Hit " }) + n, "bad"], "all" => ["cloud", "All " + n, "bad"], "stick" => ["bolt", "Hold " + n, "bad"], "fluster" => ["bolt", "Shout " + n, "bad"], "shell" => ["shield", "Shell " + n, "button"], "cover" => ["shield", "Shells " + n, "button"],
        "mend" => ["heart", "Mend " + n, "good"], "sip" => ["drop", "Sip " + n, "button"], "rouse" => ["arrow", "Rouse", "gold_dark"], "wash" => ["drop", "Wipe", "button"], "gather" => ["sun", "Gathers", "gold_dark"], "call" => ["star", "Call", "gold_dark"], _ => ["moon", "Naps", "off"]
    }
}
fn wish_says(w) { switch w { "mix" => "Wishes for a surprise: mix two colors on it.", "rest" => "Wishes for some peace: don't hit it for a turn.", "brave" => "Wishes somebody would stand up to it: block its hit.", "snack" => "Wishes for a snack: Fresh Bread, or a kind word.", "hug" => "Wishes for a kind word: Cheer it up.", _ => "Misses " + w + ": paint it " + w + "." } }
fn draw_wish(w, x, y, size) {
    plain_oval(x, y, size, size, "light");
    let p = size * 0.2; let s = size * 0.6;
    switch w {
        "mix" => { plain_oval(x + p, y + p, s * 0.62, s * 0.62, "blue"); plain_oval(x + p + s * 0.38, y + p, s * 0.62, s * 0.62, "red"); plain_oval(x + p + s * 0.19, y + p + s * 0.36, s * 0.62, s * 0.62, "yellow"); }
        "rest" => plain_sign("moon", x + p, y + p, s, s, "king"),
        "brave" => plain_sign("shield", x + p, y + p, s, s, "button"),
        "snack" => { plain_oval(x + p * 0.7, y + p * 1.3, s * 1.2, s * 0.8, "gold_dark"); for i in 0..3 { line(x + p * 1.4 + i * s * 0.28, y + p * 1.6, x + p * 1.7 + i * s * 0.28, y + p * 2.2, size * 0.05, "canyon2"); } }
        "hug" => plain_sign("heart", x + p, y + p, s, s, "heart"),
        _ => plain_sign(paint_sign(w), x + p, y + p, s, s, w)
    }
}

// What the chosen skill would do to a foe, in few words, and the color to say it in
fn preview(i, sk, j) {
    let c = this.b.crew[i];
    let f = this.b.foes[j];
    let paint = sk.coat ?? if sk.hit != () { c.paint } else { "" };
    let m = mix_of(f.paint, paint);
    if sk.encore == 1 { m = this.b.mixed; }
    let words = "";
    if sk.hit != () { let n = max(this.hit_of(c, sk), 1) * (sk.times ?? 1); n = if sk.clean == 1 { n } else { max(n - f.shell, 0) }; words = if n > 0 { "-" + n } else { "0" }; }
    else if sk.cheer != () { words = "Cheer " + (this.cheer_of(c, sk) + (if sk.peek == 1 && f.paint != "" { 2 } else { 0 }) + if (sk.hug == 1 && f.wish == "hug") || (sk.snack == 1 && f.wish == "snack") { this.might() + 1 } else { 0 }); }
    else if sk.stop == 1 { words = "Shhh"; } else if sk.turned == 1 { words = "Turn it"; } else if sk.late != () { words = "Later"; }
    if m != "" { [words, m, mix_name(m)] } else if words == "" { ["Coat", paint, ""] } else { [words, if sk.cheer != () { "purple" } else { "bad" }, ""] }
}

fn battle_land() { if this.b.tower { parse_int(make_level(this.floor).look + "") } else { this.land } }
fn draw_arena(n) {
    let s = style(n);
    if model("arena" + n) {
        for i in 0..11 { let a = -1.5 + i * 0.3; stand(n, sin(a) * 6.4, -cos(a) * 5.2 - 0.6, false); if i % 2 == 0 { stand(n, sin(a + 0.15) * 7.6, -cos(a + 0.15) * 6.8 - 0.8, false); } }
        for i in 0..5 { stand(n, -4.6 - luck(i) * 0.6, -0.5 + i * 1.3, true); stand(n, 4.6 + luck(i + 9) * 0.6, -0.5 + i * 1.3, true); }
        for i in 0..16 { let a = i * 0.393; solid_ball(#{ x: sin(a) * 3.95, y: 0.0, z: 0.5 + cos(a) * 3.3, w: 0.62, h: 0.32 + luck(i) * 0.14, color: if n == 5 { "crystal" } else { "rock" }, look: "rock" }); }
        end_model();
    }
    sky(s.sky, s.low);
    haze(s.low, 17.0, 32.0);
    if n == 5 { sunlight(-0.4, 0.8, 0.5, 0.6); }
    solid_block(#{ x: 0, y: -0.55, z: 0, w: 70, h: 1.1, d: 70, color: s.ground, look: s.look });
    solid_can(#{ x: 0, y: 0.0, z: 0.5, w: 7.9, h: 0.05, round: 0.02, color: s.path, look: if s.bed == "stone" { "stone" } else { "sand" } });
    solid_model("arena" + n, #{ x: 0, y: 0, z: 0 });
}

fn draw_battle() {
    let b = this.b;
    this.look_battle();
    this.draw_arena(this.battle_land());
    // The color grows as the foes cheer up
    if !b.tower && !this.healed[this.land] {
        let gone = 0.0; for f in b.foes { if f.gone != "" { gone += 1.0; } }
        color_in([[0.0, 2.6, 2.5 + glide("color", gone / b.foes.len()) * 9.0]], #{ x: 0, z: 0, wide: 30, gray: "#9aa0ad" });
    }
    let e = b.now;
    let part = 0.0;
    if e != () { let times = time_of_kind(e.what); part = if b.t < times[0] { b.t / times[0] } else { max(1.0 - (b.t - times[0]) / (times[1] - times[0]), 0.0) }; part = part * part * (3.0 - 2.0 * part); }
    let on = [];
    for j in 0..b.foes.len() {
        let f = b.foes[j];
        let d = content("foe " + f.k);
        let p = this.place_of("f" + j);
        if f.gone == "beaten" { solid_can(#{ x: p[0], y: 0.04, z: p[2], w: 1.0 * d.size, h: 0.07, round: 0.03, color: fade(d.color, 0.8), look: "jelly" }); continue; }
        if f.gone == "friend" { solid_goo(#{ name: "foe" + j, x: p[0] * 1.15, y: abs(wave(5.0, j)) * 0.25, z: p[2] - 1.2, w: 0.85 * d.size, h: 0.8 * d.size, turn: 0, color: mix(d.color, ["yellow", "pink", "aqua", "lime"][j % 4], 0.6), eyes: "round", mood: "joy", wears: d.wears }); continue; }
        let dx = 0.0; let dz = 0.0; let up = 0.0;
        if e != () && e.what == "foe" && e.j == j && !f.held {
            let k = f.plan.kind;
            if ["hit", "stick", "fluster"].contains(k) { let i = max(this.who_takes(f.plan.to), 0); let to = this.place_of("g" + i); dx = (to[0] - p[0]) * part * 0.75; dz = (to[2] - p[2]) * part * 0.75; up = sin(part * 3.14) * 0.5; } else { up = part * 0.6; }
        }
        let back = f.hurt * 0.25;
        solid_goo(#{ name: "foe" + j, x: p[0] + dx + (if f.hurt > 0.0 { wave(40.0, j) * f.hurt * 0.08 } else { 0.0 }), y: up, z: p[2] + dz - back, w: 1.02 * d.size, h: 0.98 * d.size, turn: -spread_x(j, b.foes.len(), 9.0), color: if f.hurt > 0.7 { "light" } else { d.color }, eyes: d.eyes, mood: if f.held { "dizzy" } else if f.hurt > 0.0 { "surprised" } else if f.plan.kind == "nap" { "sleepy" } else if f.glum * 2 <= f.top { "worried" } else if f.boss { "angry" } else { "sad" }, wears: d.wears, marks: if f.paint == "" { "belly" } else { "dipped" }, mark: if f.paint == "" { mix(d.color, "light", 0.25) } else { f.paint } });
        if f.shell > 0 { solid_ball(#{ x: p[0] + dx, y: 0.5 * d.size + up, z: p[2] + dz, w: 1.5 * d.size, h: 1.45 * d.size, d: 1.5 * d.size, color: fade("steelish", 0.3), look: "jelly" }); }
        if f.held { for i in 0..3 { solid_can(#{ x: p[0], y: 0.18 + i * 0.24 * d.size, z: p[2], w: (1.12 - i * 0.14) * d.size, h: 0.09, tilt: 6 - i * 6, color: "green" }); } for i in 0..4 { let a = i * 1.57 + 0.6; solid_ball(#{ x: p[0] + sin(a) * 0.5 * d.size, y: 0.3 + (i % 2) * 0.24, z: p[2] + cos(a) * 0.5 * d.size, w: 0.26, h: 0.12, color: "leaves2" }); } }
        if f.late > 0 { solid_block(#{ x: p[0] + 0.7 * d.size, y: 0.2, z: p[2] + 0.4, w: 0.4, h: 0.4, d: 0.4, color: "fall2" }); solid_block(#{ x: p[0] + 0.7 * d.size, y: 0.2, z: p[2] + 0.4, w: 0.42, h: 0.42, d: 0.1, color: "heart" }); }
        on.push(j);
    }
    let big = e != () && e.what == "big";
    if big {
        let up = sin(min(b.t / 0.75, 1.0) * 3.14) * 2.0;
        solid_goo(#{ name: "big", x: 0, y: up, z: 2.2 - part * 2.6, w: 2.9 + part * 0.6, h: 2.7, turn: 180.0 - part * 150.0, color: "purple", mood: if e.how == "hug" { "joy" } else { "angry" }, marks: "swirl", mark: "gold", wears: ["crown"] });
    }
    for i in 0..b.crew.len() {
        if big && b.crew[i].hp > 0 { continue; }
        let c = b.crew[i];
        let p = this.place_of("g" + i);
        let dx = 0.0; let dz = 0.0; let up = 0.0;
        if e != () && e.what == "goo" && e.i == i {
            if e.at.starts_with("f") && (e.sk.hit != () || e.sk.cheer != ()) { let to = this.place_of(e.at); dx = (to[0] - p[0]) * part * 0.72; dz = (to[2] + 0.9 - p[2]) * part * 0.9; up = sin(part * 3.14) * 0.6; } else { up = part * 0.7; }
        } else if c.front { dz = -0.7; }
        else if b.phase == "you" && e == () && i == b.pick && !c.done { up = abs(wave(4.5, 0.0)) * 0.16; }
        else if b.phase == "won" { up = abs(wave(6.0, i)) * 0.35; }
        let mood = if c.hp <= 0 { "dizzy" } else if b.phase == "won" { "joy" } else if c.hurt > 0.0 { "surprised" } else if e != () && e.what == "goo" && e.i == i && e.sk.hit != () { "angry" } else if (b.losses[i] ?? 0) >= c.hp && b.phase == "you" { "worried" } else { "happy" };
        this.draw_goo(c.k, p[0] + dx, p[2] + dz + c.hurt * 0.3, 0.98, if e != () && e.what == "goo" && e.i == i { 160.0 } else { -spread_x(i, b.crew.len(), 16.0) }, mood, if c.hp <= 0 { -0.12 } else { up }, c.k);
        if c.bubble > 0 { solid_ball(#{ x: p[0] + dx, y: 0.48 + up, z: p[2] + dz, size: 1.45, color: fade("hero", 0.26), look: "jelly" }); }
        if c.charge > 0 { solid_star(#{ x: p[0], y: 1.5, z: p[2], size: 0.35, d: 0.1, turn: this.time * 90.0, color: "gold", look: "glow" }); }
        if b.phase == "you" && e == () && i == b.pick && !c.done { solid_can(#{ x: p[0], y: 0.05, z: p[2], w: 1.5 + wave(3.0, 0.0) * 0.06, h: 0.05, color: "gold", look: "glow" }); }
    }

    /* Over the scene */
    this.look_battle();
    if this.talking() { return; }
    let ready = this.battle_ready();
    // Who each foe is after
    if b.phase == "you" {
        for j in on {
            let f = b.foes[j];
            if f.held || f.turned || !["hit", "stick", "fluster"].contains(f.plan.kind) { continue; }
            let i = this.who_takes(f.plan.to);
            if i < 0 { continue; }
            let p = this.place_of("f" + j); let q = this.place_of("g" + i);
            let a = on_screen(p[0], 0.05, p[2] + 0.6); let z = on_screen(q[0] + spread_x(j, b.foes.len(), 0.16), 0.95, q[2] - 0.3);
            if a == () || z == () { continue; }
            for k in 0..7 { let t = (k + (this.time * 0.9) % 1.0) / 7.0; let s = 0.011 + t * 0.007; plain_oval(a.x + (z.x - a.x) * t - s / 2.0, a.y + (z.y - a.y) * t - s / 2.0, s, s, fade("bad", 0.45 + t * 0.5)); }
        }
    }
    let sk = if ready { this.skills_now(b.pick)[b.skill] } else { () };
    let can = ready && b.together != true && this.can_do(b.pick, b.skill, sk);
    // As wide as there's room for beside the next foe
    let wide = 0.25;
    if b.foes.len() > 1 { let p = this.place_of("f0"); let q = this.place_of("f1"); let a = on_screen(p[0], 0.0, min(p[2], q[2])); let z = on_screen(q[0], 0.0, min(p[2], q[2])); if a != () && z != () { wide = min(wide, z.x - a.x - 0.01); } }
    let wishes = [];
    for j in on {
        let f = b.foes[j];
        let p = this.place_of("f" + j);
        let head = on_screen(p[0], p[1] * 1.12 + 0.1, p[2]);
        let foot = on_screen(p[0], 0.0, p[2] + 0.5);
        if head == () || foot == () { continue; }
        let y = max(head.y - if f.boss { 0.1 } else { 0.085 }, 0.2);
        if b.phase == "you" {
            let t = plan_tag(f);
            rect(head.x - wide / 2.0, y, wide, 0.07, 0.035, t[2]);
            plain_sign(t[0], head.x - wide / 2.0 + 0.012, y + 0.012, 0.046, 0.046, "light");
            text(t[1], head.x + 0.0265, y + 0.036, min(0.046, (wide - 0.064) * 1.7 / t[1].len()), "light");
            wishes.push([f.wish, head.x - 0.036, y - 0.064]);
        }
        rect(foot.x - wide / 2.0, foot.y - 0.012, wide, 0.056, 0.028, "shade");
        let small = 0.036; let half = wide / 2.0; let room = half - small - 0.012;
        plain_sign("heart", foot.x - half + 0.006, foot.y - 0.002, small, small, "heart"); text("" + f.hp, foot.x - half + 0.006 + small + room / 2.0, foot.y + 0.017, fits(f.hp, room, 0.046), "light");
        plain_sign("cloud", foot.x + 0.002, foot.y - 0.002, small, small, "glum"); text("" + f.glum, foot.x + 0.002 + small + room / 2.0, foot.y + 0.017, fits(f.glum, room, 0.046), "light");
        if f.shell > 0 { plain_sign("shield", foot.x + half - 0.068, foot.y - 0.086, 0.07, 0.07, "button"); text("" + f.shell, foot.x + half - 0.033, foot.y - 0.053, 0.036, "light"); }
        if f.paint != "" { plain_oval(foot.x - wide / 2.0 - 0.005, foot.y - 0.082, 0.066, 0.066, "light"); plain_sign(paint_sign(f.paint), foot.x - wide / 2.0 + 0.004, foot.y - 0.073, 0.048, 0.048, f.paint); }
        if can && this.can_aim(b.pick, sk, "f" + j) {
            let q = this.preview(b.pick, sk, j);
            // (What it takes over the name of the mix, so both can be read)
            let w = min(max(0.05 + q[0].len() * 0.0215, if q[2] == "" { 0.0 } else { 0.05 + q[2].len() * 0.0205 }), wide);
            let y = foot.y + 0.048;
            rect(foot.x - w / 2.0, y, w, if q[0] == "" || q[2] == "" { 0.056 } else { 0.092 }, 0.028, q[1]);
            if q[0] != "" { text(q[0], foot.x, y + 0.029, fits(q[0], w - 0.03, 0.038), "light"); y += 0.036; }
            if q[2] != "" { text(q[2], foot.x, y + 0.029, fits(q[2], w - 0.024, 0.036), "light"); }
        }
    }
    for w in wishes { draw_wish(w[0], w[1], w[2], 0.07); }
    for i in 0..b.crew.len() {
        let c = b.crew[i];
        if big { break; }
        let p = this.place_of("g" + i);
        let foot = on_screen(p[0], 0.0, p[2] + 0.5);
        if foot == () { continue; }
        let less = if b.phase == "you" { b.losses[i] ?? 0 } else { 0 };
        let x = foot.x - 0.1; let y = foot.y - 0.004;
        rect(x, y, 0.2, 0.06, 0.03, if c.hp <= 0 { "off" } else { "shade" });
        if c.hp <= 0 { text("dizzy", foot.x, y + 0.031, 0.04, "light"); continue; }
        plain_sign("heart", x + 0.007, y + 0.008, 0.044, 0.044, "heart"); text("" + c.hp, x + 0.082, y + 0.031, 0.044, "light");
        if less > 0 { rect(x + 0.113, y + 0.006, 0.08, 0.048, 0.022, "bad"); text("-" + less, x + 0.153, y + 0.031, 0.038 * (1.0 + max(wave(4.0, 0.0), 0.0) * 0.08), "light"); }
        if c.bubble > 0 { plain_sign("shield", x - 0.018, y - 0.055, 0.062, 0.062, "button"); text("" + c.bubble, x + 0.013, y - 0.027, 0.034, "light"); }
        if c.stuck == true { text("held", foot.x, y - 0.03, 0.036, "light"); } else if c.done && b.phase == "you" { plain_sign("check", x + 0.155, y - 0.05, 0.05, 0.05, "good"); }
        if can && sk.to != "foe" && sk.to != "foes" && this.can_aim(b.pick, sk, "g" + i) && !(sk.to == "self" && i != b.pick) { frame(x - 0.012, y - 0.012, 0.224, 0.084, 0.042, 0.007, "gold"); }
    }
    this.draw_panel(sk, ready);
    // A ring that closes as a hit lands, for a tap just in time
    if e != () && !b.hit && e.what != "end" && b.nice == 0 {
        let left = time_of_kind(e.what)[0] - b.t;
        let at = if e.what == "foe" { if ["hit", "all", "stick", "fluster"].contains(b.foes[e.j].plan.kind) { "g" + max(this.who_takes(b.foes[e.j].plan.to), 0) } else { "" } } else if e.what == "goo" { if e.at.starts_with("f") { e.at } else { "" } } else { "f0" };
        if at != "" { let p = this.place_of(at); let s = on_screen(p[0], p[1] * 0.5, p[2]); if s != () { let r = 0.2 + max(left, 0.0) * 0.55; ring(s.x - r / 2.0, s.y - r / 2.0, r, r, 0.009, if left < 0.2 { "gold" } else { fade("light", 0.6) }); } }
    }
    if b.phase == "won" && b.wait > 0.6 {
        let friends = 0; for f in b.foes { if f.gone == "friend" { friends += 1; } }
        let says = if b.tower { "Floor " + this.floor + " has its lamp" } else if this.last_fight == "B" { "Somebody has something to say" } else { "+" + b.foes.len() * 3 + " buttons" + if friends > 0 { ", and " + friends + (if friends == 1 { " new friend" } else { " new friends" }) } else { "" } };
        draw_card(#{ title: if friends == b.foes.len() { "All friends now!" } else { "Well done!" }, good: true, goo: "hero", says: says }, [["on", "Go On"]]);
    } else if b.phase == "lost" && b.wait > 0.6 { draw_card(#{ title: "Everybody's dizzy", good: false, goo: "hero", mood: "dizzy", says: "Nothing is lost. Somebody lit a fire." }, [["on", "Go On"]]); }
    if this.looking { this.draw_looking(); }
}
fn time_of_kind(what) { switch what { "goo" => [0.26, 0.55], "foe" => [0.42, 0.72], "big" => [0.75, 1.2], _ => [0.1, 0.25] } }

fn draw_panel(sk, ready) {
    let b = this.b;
    rect(-1.6, 1.09, 4.2, 0.9, 0.05, "ink");
    // The drops everybody shares
    for i in 0..6 { plain_sign("drop", 0.645 + i * 0.056, 1.105, 0.05, 0.05, if i < b.drops { "blue" } else { "slot" }); }
    if !ready {
        if b.phase == "foes" { text_left("Their turn", 0.05, 1.135, 0.046, "light"); }
        let e = b.now;
        if e != () && (e.what == "foe" || e.what == "goo") {
            let words = if e.what == "goo" { goo_name(b.crew[e.i].k) + ": " + e.sk.name } else { content("foe " + b.foes[e.j].k).name + " " + plan_says(b.foes[e.j]) };
            text(words, 0.5, 1.265, fits(words, 0.9, 0.055), "light");
        }
        if b.turn < 3 && !b.tower && this.healed_count() < 1 { text("Tap as the ring closes for a little more", 0.5, 1.38, 0.042, "soft_light"); }
        return;
    }
    let all_spots = this.spots();
    let s = spot_named(all_spots, "away");
    if s != () { rect(s.x, s.y, s.w, s.h, 0.04, "shade"); text("Slip away", s.x + s.w / 2.0, s.y + s.h / 2.0 + 0.002, 0.036, "light"); }
    rect(0.85, 0.03, 0.12, 0.1, 0.035, "button"); text("?", 0.91, 0.082, 0.07, "light");
    let c = b.crew[b.pick];
    let g = content("goo " + c.k);
    plain_oval(0.035, 1.108, 0.044, 0.044, g.color); text_left(goo_name(c.k) + ": " + sk.name, 0.09, 1.131, fits(goo_name(c.k) + ": " + sk.name, 0.53, 0.044), "light");
    text_box(if b.together == true { "Everybody sticks together! Splat hurts every foe, and Hug cheers them all up." } else { this.about_now(c, sk) }, 0.03, 1.165, 0.94, 0.12, 0.04, "soft_light");
    if b.together == true {
        for s in all_spots { if s.id == "splat" { draw_button(s, "Big Splat", "bad", true); } if s.id == "hug" { draw_button(s, "Big Hug", "purple", true); } }
    } else {
        let all = this.skills_now(b.pick);
        for s in 0..all.len() {
            let one = all[s];
            let x = 0.03 + s * 0.2375; let y = 1.3;
            let on = this.can_do(b.pick, s, one);
            if s == b.skill { rect(x - 0.009, y - 0.009, 0.2455, 0.188, 0.044, "gold"); }
            rect(x, y, 0.2275, 0.17, 0.036, if !on { "off" } else if s == 1 { "purple" } else if s == 0 { "button" } else { "chip2" });
            if s == 0 { plain_oval(x + 0.071, y + 0.01, 0.086, 0.086, "light"); plain_sign(paint_sign(c.paint), x + 0.086, y + 0.025, 0.056, 0.056, if c.paint == "clear" { "glum" } else { c.paint }); } else { sign(one.sign, x + 0.074, y + 0.012, 0.08, 0.08, if on { "light" } else { fade("light", 0.4) }); }
            text(if on && s == b.skill && !needs_aim(one) { "Go!" } else { one.name }, x + 0.114, y + 0.12, fits(one.name, 0.21, 0.037), "light");
            for k in 0..one.cost { plain_sign("drop", x + 0.114 - one.cost * 0.013 + k * 0.026, y + 0.137, 0.025, 0.025, if on { "blue" } else { "slot" }); }
        }
    }
    for s in all_spots {
        if s.id == "together" { draw_button(s, if b.together == true { "Never mind" } else { "Stick Together!" }, "gold_dark", true); }
        if s.id == "end" { draw_button(s, "End Turn", "chip2", true); }
    }
    let left = 0; for q in b.crew { if !q.done { left += 1; } }
    if !this.can_join() { text_left(left + (if left == 1 { " goo" } else { " goos" }) + " to go", 0.05, 1.533, 0.04, "soft_light"); }
}

fn draw_looking() {
    rect(-1.6, -0.5, 4.2, 2.6, 0.0, fade("ink", 0.92));
    text("Who's here?", 0.5, 0.075, 0.07, "light");
    let y = 0.14;
    for j in this.up_foes() {
        let f = this.b.foes[j]; let d = content("foe " + f.k);
        rect(0.04, y, 0.92, 0.315, 0.05, "chip");
        goo(#{ name: "look" + j, x: 0.06, y: y + 0.03, size: 0.17, color: d.color, eyes: d.eyes, mood: "sad" });
        text_left(d.name, 0.26, y + 0.045, 0.05, "light");
        text_left("Now: " + plan_says(f), 0.26, y + 0.1, fits("Now: " + plan_says(f), 0.68, 0.038), "gold");
        text_box(d.about, 0.26, y + 0.13, 0.68, 0.07, 0.036, "soft_light");
        draw_wish(f.wish, 0.07, y + 0.222, 0.075);
        text_box(wish_says(f.wish), 0.16, y + 0.215, 0.78, 0.09, 0.037, "light");
        y += 0.33;
    }
    text("Tap to go back", 0.5, 1.54, 0.044, "soft_light");
}

/* ---- Drawing the other screens ---- */

fn draw_menu() {
    rect(-1.6, -0.5, 4.2, 2.6, 0.0, "backpack");
    let all = this.spots();
    for s in all { if s.id.starts_with("tab ") { let on = s.id == "tab " + this.tab; rect(s.x, s.y, s.w, s.h, 0.04, if on { "button" } else { "chip" }); text(s.label, s.x + s.w / 2.0, s.y + s.h / 2.0 + 0.002, 0.044, if on { "light" } else { "soft_light" }); } }
    let s = spot_named(all, "shut");
    if s != () { rect(s.x, s.y, s.w, s.h, 0.04, "bad"); sign("cross", s.x + 0.035, s.y + 0.02, 0.06, 0.06, "light"); }
    switch this.tab { "goos" => this.draw_friends(all), "places" => this.draw_places(all), _ => this.draw_book() }
}
fn draw_friends(all) {
    for s in all {
        if !s.id.starts_with("open ") { continue; }
        let k = s.id.sub_string(5); let g = content("goo " + k);
        rect(s.x, s.y, s.w, s.h, 0.03, if k == this.open { "button" } else { "chip" });
        goo(#{ name: "face " + k, x: s.x + 0.012, y: s.y + 0.02, size: 0.105, color: g.color, mood: if this.crew.contains(k) { "happy" } else { "asleep" }, clear: if k == "um" { 1.0 } else { 0.7 } });
        text(g.name, s.x + s.w / 2.0, s.y + 0.148, fits(g.name, 0.12, 0.034), "light");
        if this.crew.contains(k) { plain_sign("check", s.x + 0.088, s.y + 0.004, 0.04, 0.04, "green"); }
    }
    let k = this.open; let g = content("goo " + k);
    rect(0.03, 0.37, 0.94, 0.245, 0.045, "chip");
    goo(#{ name: "big face", x: 0.05, y: 0.39, size: 0.2, color: g.color, mood: "joy", clear: if k == "um" { 1.0 } else { 0.7 } });
    text_left(g.name, 0.27, 0.425, 0.06, "light");
    plain_sign("heart", 0.27, 0.465, 0.045, 0.045, "heart"); text_left("" + this.hearts_of(k), 0.32, 0.489, 0.044, "light");
    plain_sign("bolt", 0.395, 0.465, 0.045, 0.045, "gold"); text_left("" + (this.might() + g.hit + (this.charm_of(k).hit ?? 0)), 0.44, 0.489, 0.044, "light");
    plain_oval(0.503, 0.463, 0.05, 0.05, "light"); plain_sign(paint_sign(g.paint), 0.51, 0.47, 0.036, 0.036, if g.paint == "clear" { "glum" } else { g.paint });
    text_box(g.about, 0.27, 0.515, 0.68, 0.09, 0.037, "soft_light");
    let c = spot_named(all, "crew");
    if c != () { draw_button(c, if this.crew.contains(k) { "Rest" } else { "Come along" }, if this.crew.contains(k) { "off" } else { "good" }, this.crew.contains(k) || this.crew.len() < 4); }
    text_left("Skills: choose two", 0.05, 0.643, 0.036, "soft_light");
    let who = #{ power: this.might() + g.hit - 1 + (this.charm_of(k).hit ?? 0), kind: this.might() + (this.charm_of(k).cheer ?? 0), warm: 0, charge: 0 };
    for s in all {
        if s.id.starts_with("skill ") {
            let sk = content("skill " + s.id.sub_string(6));
            let on = this.set[k].contains(s.id.sub_string(6));
            rect(s.x, s.y, s.w, s.h, 0.032, if on { "good" } else { "chip" });
            sign(sk.sign, s.x + 0.015, s.y + 0.02, 0.075, 0.075, "light");
            text_left(sk.name, s.x + 0.11, s.y + 0.032, 0.042, "light");
            for i in 0..sk.cost { plain_sign("drop", s.x + 0.86 - i * 0.045, s.y + 0.01, 0.04, 0.04, "blue"); }
            text_box(this.about_now(who, sk), s.x + 0.11, s.y + 0.05, 0.81, 0.078, 0.038, if on { "light" } else { "soft_light" });
        }
        if s.id.starts_with("charm ") {
            let id = s.id.sub_string(6); let ch = content("charm " + id);
            let on = this.wear[k] == id;
            let used = ""; for q in this.friends { if q != k && this.wear[q] == id { used = q; } }
            rect(s.x, s.y, s.w, s.h, 0.028, if on { "good" } else { "chip" });
            text_box(ch.name, s.x + 0.008, s.y + 0.008, s.w - 0.016, s.h - 0.016, 0.038, if used == "" { "light" } else { "soft_light" });
            if used != "" { plain_oval(s.x + s.w - 0.032, s.y + 0.004, 0.028, 0.028, content("goo " + used).color); }
        }
    }
    text_left(if this.charms.len() == 0 { "Things to wear are in the chests you find" } else { "Things to wear: one for each goo" }, 0.05, 1.246, 0.036, "soft_light");
}
fn draw_places(all) {
    let lands = content("lands");
    for n in 0..6 {
        let y = 0.18 + n * 0.165;
        let open = n <= this.reached;
        let st = style(n);
        rect(0.05, y, 0.62, 0.15, 0.04, if open { if this.healed[n] { mix(st.tree, "ink", 0.3) } else { "chip2" } } else { "chip" });
        text_left(if open { lands[n].name } else { "Somewhere further on" }, 0.17, y + 0.052, 0.045, if open { "light" } else { "soft_light" });
        if open { text_left(if n == this.land { "You're here" } else { lands[n].town }, 0.17, y + 0.107, 0.036, if this.healed[n] { "light" } else { "soft_light" }); }
        if this.healed[n] { sign("star", 0.07, y + 0.035, 0.08, 0.08, "gold"); } else { plain_oval(0.07, y + 0.035, 0.08, 0.08, if open { "soft" } else { "slot" }); text("" + (n + 1), 0.11, y + 0.077, 0.05, "light"); }
        let s = spot_named(all, "far " + n);
        if s != () { draw_button(s, "Far fire", "button", true); }
    }
    let t = spot_named(all, "tower");
    if t != () { draw_button(t, "The Tower of Nightlights", "king", true); }
    let q = spot_named(all, "quick");
    if q != () { rect(q.x, q.y, q.w, q.h, 0.045, "chip"); text_left("Quick battles", 0.1, q.y + 0.062, 0.046, "light"); rect(0.78, q.y + 0.025, 0.14, 0.07, 0.035, if this.quick { "good" } else { "off" }); let x = glide("quick", if this.quick { 1.0 } else { 0.0 }); plain_oval(0.787 + x * 0.07, q.y + 0.032, 0.056, 0.056, "light"); }
}
fn draw_book() {
    let names = ["mope", "prick", "muff", "clink", "huff", "rattle", "barn", "driz", "nip", "duff", "glare", "cact", "heck", "under5", "hand5", "cap", "lamp6", "snuff", "yawn", "echo", "drip", "snip", "clonk", "soggs", "noonie", "harr", "king", "tired"];
    let n = 0;
    for i in 0..names.len() {
        let k = names[i]; let d = content("foe " + k); let have = (this.book[k] ?? 0) > 0;
        if have { n += 1; }
        let x = 0.03 + (i % 5) * 0.19; let y = 0.24 + (i / 5) * 0.22;
        rect(x, y, 0.18, 0.21, 0.035, if have { "chip2" } else { "chip" });
        if have { goo(#{ name: "book " + k, x: x + 0.03, y: y + 0.02, size: 0.12, color: mix(d.color, "yellow", 0.25), eyes: d.eyes, mood: "joy" }); text(d.name, x + 0.09, y + 0.18, fits(d.name, 0.17, 0.034), "light"); }
        else { plain_oval(x + 0.045, y + 0.045, 0.09, 0.09, "slot"); text("?", x + 0.09, y + 0.092, 0.06, "soft_light"); }
    }
    text(n + " of " + names.len() + " foes are friends now", 0.5, 0.19, 0.046, "light");
}

fn draw_stall() {
    this.draw_land(); this.look();
    rect(0.03, 0.42, 0.94, 0.88, 0.06, "shade");
    let who = content("people")[content("folk")[this.land][1]];
    text(who.who + "'s stall", 0.5, 0.485, 0.06, "light");
    coin_badge("" + this.coins, 0.35, 0.525, 0.3);
    draw_shop(this.stall_items(), this.coins, 0.63, 0.42);
    text("Buttons lie about, and battles bring more", 0.5, 1.12, 0.04, "light");
    let words = "Heart jelly gives everybody one more heart"; for it in this.stall_items() { if it.id != "jelly" { words = it.name + ": " + content("charm " + it.id).about; } }
    text(words, 0.5, 1.19, fits(words, 0.88, 0.04), "light");
    draw_button(spot_named(this.spots(), "leave"), "Goodbye", "button", true);
}

fn draw_tower() {
    camera(0, 3.6, 12.8, 0, 2.9, 0, 42);
    sky("sky6", "low6"); haze("low6", 22.0, 60.0); sunlight(-0.4, 0.8, 0.5, 0.6);
    solid_block(#{ x: 0, y: -0.55, z: 0, w: 90, h: 1.1, d: 90, color: "night", look: "grass" });
    if model("wood6") { for i in 0..12 { let a = -1.4 + i * 0.25; stand(5, sin(a) * 9.0, -cos(a) * 6.0, false); } end_model(); }
    solid_model("wood6", #{ x: 0, y: 0, z: 0 });
    if model("storey") { solid_can(#{ x: 0, y: 0.75, z: 0, w: 3.4, h: 1.5, top: 0.94, color: "marble", look: "stone" }); solid_can(#{ x: 0, y: 1.5, z: 0, w: 3.7, h: 0.18, round: 0.05, color: "roof6" }); end_model(); }
    // Those below this floor have their lamps lit, and the rest goes up into the clouds
    for i in 0..6 {
        let floor = this.floor + i - if this.floor < 2 { 0 } else { 1 };
        let y = 1.5 * i;
        solid_model("storey", #{ x: 0, y: y, z: 0 });
        let lit = floor < this.floor;
        solid_can(#{ x: 0, y: y + 0.75, z: 1.68, w: 0.95, h: 0.14, tilt: 90, color: "roof6" });
        solid_can(#{ x: 0, y: y + 0.75, z: 1.72, w: 0.76, h: 0.14, tilt: 90, color: if lit { "glow" } else { "dusk" }, look: if lit { "glow" } else { "plain" } });
    }
    let i = 0; for k in this.crew { this.draw_goo(k, -2.0 + i * 1.33, 4.6, 0.95, -(i - 1.5) * 12.0, "happy", 0.0, k); i += 1; }
    if this.talking() { return; }
    let l = make_level(this.floor);
    rect(0.05, 0.03, 0.9, 0.36, 0.05, "shade");
    text("Floor " + this.floor, 0.5, 0.09, 0.085, "light");
    let n = l.foes.len();
    for i in 0..n { let d = content("foe " + l.foes[i]); let x = 0.5 + spread_x(i, n, 0.2) - 0.06; goo(#{ name: "up" + i, x: x, y: 0.14, size: 0.12, color: d.color, eyes: d.eyes, mood: "sad" }); text(d.name, x + 0.06, 0.29, fits(d.name, 0.19, 0.034), "light"); }
    text(twist_says(l.twist), 0.5, 0.345, 0.04, "gold");
    if this.most_floor > 0 { badge("Highest: " + this.most_floor, 0.32, 0.41, 0.36); }
    for s in this.spots() { if s.id == "climb" { draw_button(s, "Go In", "good", true); } else { draw_button(s, if s.id == "team" { "Friends" } else { "Back" }, "button", true); } }
}

fn draw() {
    switch this.mode {
        "battle" => this.draw_battle(),
        "menu" => this.draw_menu(),
        "stall" => if this.talking() { this.draw_walk(); } else { this.draw_stall(); },
        "tower" => this.draw_tower(),
        "card" => {
            this.draw_land();
            if !this.talking() {
                let l = content("lands")[this.land];
                let says = if this.land == 5 { "Every color is back. A tower is waiting." } else { "Everybody has 2 more hearts" + if this.land == 1 || this.land == 3 { ", and hits harder" } else { "" } };
                draw_card(#{ title: if this.land == 5 { "Good night, King" } else { l.color + " is home!" }, good: true, goo: "hero", says: says }, this.home_buttons());
            }
        }
        "down" => { this.draw_land(); if !this.talking() { draw_card(#{ title: "Awake again", good: true, goo: "hero", mood: "happy", says: "You have everything you had before" }, [["again", "Try Again"], ["easy", "Easier"], ["fire", "Rest"]]); } }
        _ => this.draw_walk()
    }
    this.draw_note(if this.mode == "menu" { 1.55 } else { 0.27 });
    if this.talking() { this.draw_talk(); }
}
