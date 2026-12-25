// Goo Tug. The rope runs from the far end of the view to the near one, over a puddle in the middle. Side 1 is you, or blue, at the near
// end, and side 2 the rival, or red. `pull` is how far the rope has gone: 1 is a fall for side 2, and -1 for side 1. Whoever gets two
// falls wins.
//
// A bar is some beats to tap along with (`build`), the call, and two beats of rest. Tapping on the beat gives grip, once a beat: more taps
// only spoil it, so nobody is ever better off for tapping fast. The pad tapped shows in how a goo stands, and the one tapped on the call
// is what it does: 0 heave, 1 dig in, 2 slack. Each beats the next one, and slack beats heave.
//
// `taps` has for each side what it tapped on each beat: () or [pad, how near the beat from 0 to 1]. The goo's own taps for a bar are all
// drawn as the bar begins, in `mind`, from what was played in bars before it (`calls`), so it never sees what you're about to call.

fn versus() { #{ title: "Goo Tug", cup: "The Mudpie Cup", cup_says: "Eight ropes and a story", solo_says: "Any place, three goos", two_says: "One rope, two ends", pick: "Choose a place", two_tips: "Put the phone between you. Tap your own three pads on the beat." } }

fn start(puzzle) {
    #{
        v: 1, vs: new_versus(), talk: [], said: 0, told: [], phase: "idle", time: 0.0, zero: 0.0, bar: 0, step: 0, taps: [[], []], mind: (), calls: [[], []], pull: 0.0, from: 0.0, moved: 0.0, shown: 0.0,
        falls: [0, 0], result: (), judged: false, gold: -1, bars: 0, seen: [], pressed: (), hit: [[0, -9.0], [0, -9.0]], turned: true, keyed: false, fell: 0, fell_at: 0.0, down: []
    }
}
fn build() { this.vs_arena().build }
fn beats() { this.vs_arena().build + 3 }
fn long() { 60.0 / (this.vs_arena().pace * if this.vs_arena().faster != () { 1.0 + 0.13 * (this.falls[0] + this.falls[1]) } else { 1.0 }) }
fn call_name(k) { ["Heave", "Dig in", "Slack"][k] }
fn call_sign(k) { ["bolt", "shield", "leaf"][k] }
// How far off a beat a tap can be and still count
fn near() { 0.25 }

fn match_begins() { this.falls = [0, 0]; this.calls = [[], []]; this.bar = (random() * 4.0).to_int(); this.turned = !this.keyed; this.pull = 0.0; this.moved = 0.0; this.shown = 0.0; this.bars = 0; this.seen = fingers().map(|f| f.id); this.pressed = (); this.rope_begins(); }
fn rope_begins() { this.pull = 0.0; this.shown = 0.0; this.moved = 0.0; this.fell = 0; this.bars = 0; this.phase = "play"; this.zero = this.time + this.long() * 3.0; this.bar_begins(); }
fn bar_begins() {
    this.step = 0; this.judged = false; this.result = (); this.taps = [[], []]; for i in 0..=this.build() { this.taps[0].push(()); this.taps[1].push(()); }
    this.gold = if this.vs_arena().gold != () { (random() * 3.0).to_int() } else { -1 };
    if !this.vs_two() { this.mind = new_mind(this.vs_foe(), this.build(), this.calls[0], this.gold); }
    // (A demo's blue side plays as a goo does, from what red called before)
    this.hand = if demo() { new_mind(this.vs_foe(), this.build(), this.calls[1], this.gold) } else { () };
}

/* ---- The rules ---- */

// How well a tap fits its beat, from 0 to 1
fn fit(off) { limit(1.0 - (abs(off) - 0.07) / 0.18 * 0.7, 0.0, 1.0) }
fn tap(side, pad) {
    this.hit[side] = [pad, this.time];
    if this.phase != "play" || this.vs_away() { return; }
    let at = (this.time - this.zero) / this.long(); let i = at.round().to_int(); let off = abs(at - i) * this.long();
    if i < 0 || i > this.build() { return; }
    let had = this.taps[side][i];
    if had == () && off <= near() { this.taps[side][i] = [pad, fit(off)]; if side == 0 || this.vs_two() { sound(if off < 0.09 { "good" } else { "tap" }); } }
    // Another tap in the same beat, or one between beats, only loosens the grip
    else if i < this.build() { this.taps[side][i] = if had == () { [pad, 0.0] } else { [had[0], had[1] * 0.4] }; }
    else if had != () { this.taps[side][i] = [had[0], had[1] * 0.4]; }
}
fn grip(side) { let sum = 0.0; let n = this.build(); for i in 0..n { let t = this.taps[side][i]; if t != () { sum += t[1]; } } sum / n }

// What two calls do (-1 is none), with each side's grip: who wins it, or 0, and how far the rope goes to side 1
fn pull_of(a, b, grip_a, grip_b, gold) {
    if a == b { let by = if a < 0 { 0.0 } else { (grip_a - grip_b) * 0.24 }; return [0, by]; }
    let side = if b < 0 || (a >= 0 && (a + 1) % 3 == b) { 1 } else { 2 };
    let chosen = if side == 1 { a } else { b };
    let far = 0.34 + 0.16 * if side == 1 { grip_a - grip_b } else { grip_b - grip_a };
    if chosen == gold { far *= 1.6; }
    [side, if side == 1 { far } else { -far }]
}
fn wind(bar) { if bar % 2 == 0 { 1.0 } else { -1.0 } }

fn judge() {
    this.judged = true; let n = this.build(); let chosen = [-1, -1];
    for s in 0..2 { let t = this.taps[s][n]; if t != () && t[1] > 0.0 { chosen[s] = t[0]; this.calls[s].push(t[0]); if this.calls[s].len() > 12 { this.calls[s].remove(0); } } }
    let r = pull_of(chosen[0], chosen[1], this.grip(0), this.grip(1), this.gold); let by = r[1]; let a = this.vs_arena();
    // The wind blows one way in one bar and the other way in the next. On ice, the rope goes on a bit as it last did
    if a.wind != () { by += 0.12 * wind(this.bar); }
    if a.ice != () { by += this.moved * 0.35; }
    this.from = this.pull; this.pull += by; this.moved = by; this.bars += 1;
    this.result = #{ side: r[0], calls: chosen, by: by, at: this.time };
    if r[0] > 0 { sound(["heave", "dig", "slack"][chosen[r[0] - 1]]); if chosen[r[0] - 1] == 0 { shake(0.12); } } else { sound("even"); }
}
fn on_bar_end() {
    this.bar += 1; this.zero += this.beats() * this.long();
    // After a while, whoever is ahead has it
    if abs(this.pull) >= 0.999 || (this.bars >= 10 && abs(this.pull) > 0.001) {
        let side = if this.pull > 0.0 { 1 } else { 2 };
        this.falls[side - 1] += 1; this.fell = 3 - side; this.fell_at = this.time; this.phase = "fall"; sound("splash"); shake(0.35); if side == 1 || this.vs_two() { sound("cheer"); } return;
    }
    this.bar_begins();
}

/* ---- The goo's own bar ---- */

fn new_mind(foe, build, calls, gold) {
    // Some goos remember what you chosen, and expect more of it. The rest is luck
    let chosen = (random() * 3.0).to_int(); let roll = random();
    if calls.len() >= 2 && roll < foe.learns {
        let sums = [0, 0, 0]; let last = calls[calls.len() - 1];
        for i in 0..calls.len() { sums[calls[i]] += 2; if i > 0 && calls[i - 1] == last { sums[calls[i]] += 3; } }
        let top = 0; for k in 1..3 { if sums[k] > sums[top] { top = k; } }
        chosen = (top + 2) % 3;
    } else if gold >= 0 && roll > 0.72 { chosen = gold; }
    // How it stands before the call tells what it'll do, for a goo that can't hide it
    let honest = random() < foe.honest; let other = (chosen + 1 + (random() * 2.0).to_int()) % 3; let taps = [];
    for i in 0..build { let sure = random(); taps.push([if i < foe.tells { (random() * 3.0).to_int() } else if honest { chosen } else { other }, (random() - 0.5) * 2.0 * foe.off, sure > foe.misses]); }
    taps.push([chosen, (random() - 0.5) * 1.2 * foe.off, true]);
    #{ taps: taps }
}
fn mind_taps() {
    this.taps_of(1, this.mind);
    if demo() && this.hand != () { this.taps_of(0, this.hand); }
}
fn taps_of(side, mind) {
    for i in 0..mind.taps.len() {
        let t = mind.taps[i];
        if this.taps[side][i] == () && t[2] && this.time >= this.zero + i * this.long() + t[1] {
            this.taps[side][i] = [t[0], fit(t[1])]; this.hit[side] = [t[0], this.time];
            if side == 0 { sound(if abs(t[1]) < 0.09 { "good" } else { "tap" }); }
        }
    }
}

/* ---- Moments ---- */

fn on_frame(seconds) {
    // A demo leaves whatever was going on, and the shared code starts its own matches, against the hardest goo
    if demo() && this.demoing != true { this.demoing = true; this.vs.screen = "menu"; this.talk = []; }
    // (A story used to leave a cup match without its rope, and it was kept that way)
    if type_of(this.pull) == "array" { this.pull = 0.0; this.from = 0.0; this.shown = 0.0; this.result = (); }
    if this.vs_frame(seconds) { return true; }
    this.time += seconds;
    this.new_fingers(); this.down = this.down.filter(|k| held(k));
    // The rope goes to where it's pulled
    if this.result != () { let p = limit((this.time - this.result.at) / 0.55, 0.0, 1.0); this.shown = this.from + (this.pull - this.from) * p * p * (3.0 - 2.0 * p); }
    if this.phase == "play" {
        this.music();
        if !this.vs_two() { this.mind_taps(); }
        let at = (this.time - this.zero) / this.long();
        if !this.judged && this.time > this.zero + this.build() * this.long() + near() + 0.01 { this.judge(); }
        if at >= this.beats() - 0.5 { this.on_bar_end(); }
    } else if this.phase == "fall" && this.time - this.fell_at > 1.9 {
        if max(this.falls[0], this.falls[1]) >= 2 {
            let side = if this.falls[0] > this.falls[1] { 1 } else { 2 }; let lost = min(this.falls[0], this.falls[1]);
            this.phase = "idle"; sound(if side == 1 || this.vs_two() { "win" } else { "lose" });
            this.match_over(side, if lost == 0 { 3 } else { 2 }, "" + max(this.falls[0], this.falls[1]) + " falls to " + lost);
        } else { this.rope_begins(); }
    }
    true
}

// Drums for the beats, a louder one for the call, and a tune that walks under them. Each note is handed over a little early
fn music() {
    let notes = []; let a = this.vs_arena(); let long = this.long(); let n = this.build();
    while this.step < this.beats() * 2 && this.zero + this.step * long / 2.0 < this.time + 0.3 {
        let at = this.zero + this.step * long / 2.0; let i = this.step / 2; let on = this.step % 2 == 0;
        // (In the cave, only the first beat is heard, and the rest are yours to count)
        let quiet = a.quiet != () && i > 0 && i <= n;
        if at > this.time - 0.05 && !quiet {
            let root = [0, 5, 7, 3][this.bar % 4] + a.key;
            if on && i < n { notes.push(#{ sound: "drum", at: at, up: i * 2 }); notes.push(#{ sound: "bass", at: at, up: root + [0, 4, 7, 9][i] }); }
            else if on && i == n { notes.push(#{ sound: "drum", at: at, up: -5, loud: 1.3 }); notes.push(#{ sound: "clap", at: at }); notes.push(#{ sound: "bass", at: at, up: root + 12 }); }
            else if !on && i < n { notes.push(#{ sound: "hat", at: at }); }
            else if i > n { notes.push(#{ sound: "bass", at: at, up: root + if on { 7 } else { 4 }, loud: 0.5 }); }
        }
        this.step += 1;
    }
    if notes.len() > 0 { play_notes(this.time, notes); }
}

/* ---- Presses and keys ---- */

// (A press comes with on_press at once, and those of a second finger are found among all fingers)
fn new_fingers() {
    let now = [];
    for f in fingers() {
        now.push(f.id);
        if this.seen.contains(f.id) || (this.pressed != () && distance(this.pressed[0], this.pressed[1], f.from_x, f.from_y) < 0.001) { continue; }
        this.tap_at(f.from_x, f.from_y);
    }
    this.seen = now; this.pressed = ();
}
fn tap_at(x, y) {
    let high = view_height(); let k = limit((x * 3.0).to_int(), 0, 2);
    if !this.vs_two() { if y > 0.3 { this.tap(0, k); } return; }
    if y > high / 2.0 { this.tap(0, k); } else { this.tap(1, if this.turned { 2 - k } else { k }); }
}
fn on_press(x, y) { this.keyed = false; if this.vs_away() { return false; } if this.vs_two() { this.turned = true; } this.pressed = [x, y]; this.tap_at(x, y); true }
fn on_key(key) {
    this.keyed = true;
    if this.vs_key(key) { return true; }
    if this.vs_away() { return false; }
    let two = this.vs_two(); let side = 0; let k = ["ArrowLeft", "ArrowDown", "ArrowRight"].index_of(key);
    if k < 0 { k = ["a", "s", "d"].index_of(key); if k >= 0 && two { side = 1; } }
    if k < 0 { k = ["2:ArrowLeft", "2:ArrowDown", "2:ArrowRight"].index_of(key); if k >= 0 && two { side = 1; } }
    if k < 0 { return is_steering(key); }
    // (A key that's held down is one tap)
    if this.down.contains(key) { return true; }
    this.down.push(key); if two { this.turned = false; }
    this.tap(side, k); true
}
fn hold_spot() { if this.vs_two() { #{ id: "hold", x: 0.0, y: view_height() / 2.0 - 0.05, w: 0.1, h: 0.1, label: "Stop for a moment" } } else { #{ id: "hold", x: 0.02, y: 0.16, w: 0.1, h: 0.1, label: "Stop for a moment" } } }
fn spots() { if this.vs_away() { this.vs_spots() } else { [this.hold_spot()] } }
fn on_spot(id) { this.vs_spot(id) }
fn finished() { false }
fn status() { "" }

/* ---- Drawing ---- */

fn look_at(game) { if game.vs_two() && game.vs.screen != "menu" { camera(0, 21.0, 0, 0, 0, 0, 25.0); camera_up(0, 0, -1); } else { camera(0, 11.5, 10.4, 0, 0, 0.55, 31.5); } }

fn make_place(n) {
    if !model("place" + n) { return; }
    let a = content("arenas")[n];
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 1, d: 44, color: a.ground, look: a.look });
    // The way the rope runs along, with a line on each side of the puddle
    solid_block(#{ x: 0, y: -0.03, z: 0, w: 2.7, h: 0.14, d: 10.6, round: 0.06, color: mix(a.track, "#ffffff", 0.25) }); solid_block(#{ x: 0, y: 0.03, z: 0, w: 2.4, h: 0.06, d: 10.3, round: 0.02, color: a.track, look: "sand" });
    // Ground worn by many feet, a rope laid along each side between pegs, and a row of flags at each end
    for i in 0..22 { let x = (luck(i * 3 + n) - 0.5) * 1.7; let z = (if i % 2 == 0 { 1 } else { -1 }) * (1.7 + luck(i * 5 + n) * 3.1); solid_can(#{ x: x, y: 0.056, z: z, w: 0.3 + luck(i) * 0.3, d: 0.22 + luck(i + 7) * 0.2, h: 0.012 + (i % 3) * 0.002, color: mix(a.track, a.rim, 0.3) }); }
    for s in [-1, 1] {
        for k in 0..11 { stand_can(s * 1.33, 0.0, -5.1 + k * 1.02, 0.13, 0.3, 0.8, "#fff3dc"); put_ball(s * 1.33, 0.32, -5.1 + k * 1.02, 0.15, if k % 2 == 0 { "#ff5f5f" } else { "#ffd04a" }); }
        solid_can(#{ x: s * 1.33, y: 0.2, z: 0, w: 0.06, h: 10.2, tilt: 90, color: "#ffe9b0" });
        for e in [-1, 1] { stand_can(e * 1.62, 0.0, s * 5.5, 0.15, 1.7, 0.75, "#ffffff"); put_ball(e * 1.62, 1.76, s * 5.5, 0.24, "#ffd04a"); }
        solid_can(#{ x: 0, y: 1.55, z: s * 5.5, w: 0.05, h: 3.2, roll: 90, color: "#ffffff" }); for k in 0..7 { let x = (k - 3) * 0.44; solid_can(#{ x: x, y: 1.36, z: s * 5.5, w: 0.36, d: 0.05, h: 0.34, top: 0, tilt: 180, color: ["#ff5f5f", "#ffd04a", "#4aa8f5", "#5fca62"][k % 4] }); }
    }
    for s in [-1, 1] { put_box(0, 0.065, s * 1.28, 2.4, 0.012, 0.1, "#ffffff"); }
    for k in 0..9 { let an = k * 0.698; put_can(sin(an) * 0.55, 0.05, cos(an) * 0.42, 0.95, 0.06, a.rim); }
    solid_can(#{ x: 0, y: 0.09, z: 0, w: 1.75, h: 0.03, color: a.puddle, look: "water" });
    for i in 0..26 {
        let turn = if i % 2 == 0 { 1.0 } else { -1.0 }; let k = i / 2; let s = 0.65 + luck(k * 7 + n) * 0.6; let x = turn * (4.9 + luck(k * 3 + n * 5) * 1.5); let z = turn * (-5.4 + k * 0.92);
        switch a.around {
            "trees" => if k % 3 == 2 { put_bush(x, 0, z, 0.9 * s, 0.6 * s, "leaves"); } else { solid_tree(#{ x: x + turn * 0.3, y: 0, z: z, w: 1.2 * s, h: 1.5 * s, color: "leaves", trunk: "wood", seed: i + n * 30 }); },
            "pines" => solid_tree(#{ x: x + turn * 0.2, y: 0, z: z, w: 1.0 * s, h: 1.8 * s, kind: "pine", color: a.leaf, trunk: "wood", seed: i + n * 30 }),
            "crystals" => grow_crystals(x, 0, z, 0.9 * s, if k % 2 == 0 { "#a77bff" } else { "#5fd8ff" }, "glow"),
            "caps" => grow_toadstool(x, 0, z, 0.9 * s, if k % 2 == 0 { "#ff7f9f" } else { "#ffb84a" }),
            "cactus" => grow_cactus(x, 0, z, 0.7 * s, 1.2 * s, "leaves", i),
            _ => solid_ball(#{ x: x, y: 0.12, z: z, w: 1.0 * s, h: 0.7 * s, d: 0.9 * s, color: a.ground, look: "rock" })
        }
    }
    end_model();
}

// Those who watch, on benches along both sides of the rope. A good pull gets some of them up, and a fall into the puddle all
fn draw_crowd(a) {
    let two = this.vs_two(); let glad = 0.0; let sad = false;
    if this.vs.screen == "over" { glad = if this.vs.winner == 1 || two { 1.0 } else { 0.2 }; }
    else if this.phase == "fall" { if this.fell == 2 || two { glad = 1.0; } else { sad = true; } }
    else if this.result != () && this.time - this.result.at < 0.9 && (this.result.side == 1 || two && this.result.side == 2) { glad = 0.45; }
    for s in [-1, 1] { draw_stand(#{ x: s * 2.55, y: 0.0, z: -0.4, turn: -s * 90, seats: 9, rows: 2, size: 0.78, color: mix(a.track, "#ffffff", 0.45), glad: glad, sad: sad, key: this.vs.arena * 2 + (s + 1) / 2 }); }
}

// How a side stands: what it last tapped, or what it did once the bar is judged
fn stance(s) {
    if this.phase != "play" { return -1; }
    if this.result != () { return this.result.calls[s]; }
    if this.time - this.hit[s][1] < this.long() * 1.3 { this.hit[s][0] } else { -1 }
}
fn draw_team(s) {
    let look = this.vs_look(s + 1); let out = if s == 0 { 1.0 } else { -1.0 }; let two = this.vs_two(); let away = two && s == 1 && this.turned;
    let stance = this.stance(s); let won = this.result != () && this.result.side == s + 1; let lost = this.result != () && this.result.side == 2 - s;
    // (The rope pulled to side 1 brings side 2 to the puddle)
    let shift = this.shown * 1.25; let beat = (this.time - this.zero) / this.long(); let bob = if this.phase == "play" { max(1.0 - (beat - beat.floor()) * 2.4, 0.0) * 0.06 } else { 0.0 };
    let age = if this.result != () { this.time - this.result.at } else { 9.0 }; let tug = if age < 0.5 { sin(age / 0.5 * 3.1416) } else { 0.0 };
    for i in 0..3 {
        let k = 2 - i; let size = if k == 0 { 0.98 } else { 0.8 }; let z = out * (2.05 + k * 0.98) + shift; let x = if k % 2 == 0 { 0.13 } else { -0.13 }; let y = 0.06 + bob * if k == 1 { 0.4 } else { 1.0 }; let mood = "happy"; let tilt = if two { -58 } else { -26 };
        switch stance { 0 => { z += out * 0.14; tilt += if two { 0 } else { -10 }; mood = "surprised"; } 1 => { y -= 0.13; mood = "worried"; size *= 1.06; } 2 => { z -= out * 0.12; mood = "sleepy"; } }
        if won { mood = "joy"; z += out * tug * 0.2; } else if lost { mood = "surprised"; z -= out * tug * 0.2; if stance == 0 && this.result.calls[1 - s] == 2 { mood = "dizzy"; y += abs(tug) * 0.25; } }
        if this.phase == "fall" {
            let t = this.time - this.fell_at;
            if this.fell == s + 1 { if k == 0 { let p = min(t / 0.55, 1.0); z = z + (out * 0.12 - z) * p; y = 0.06 + sin(p * 3.1416) * 1.0 - p * 0.12; mood = if p < 1.0 { "surprised" } else { "dizzy" }; } else { mood = "surprised"; } }
            else { mood = "joy"; y += abs(sin(t * 6.0 + k)) * 0.35; }
        } else if this.vs.screen == "over" { mood = if this.vs.winner == s + 1 { "joy" } else { "sad" }; }
        let color = if k == 0 { look.color } else { mix(look.color, if k == 1 { "#ffffff" } else { "#20204a" }, 0.18) };
        let g = #{ name: "tug " + s + k, x: x, y: y, z: z, size: size, color: color, mood: mood, turn: if away { 180 } else { 0 }, tilt: tilt };
        if k == 0 { g.eyes = look.eyes; g.wears = look.wears; }
        solid_goo(g);
    }
}
fn draw_rope() {
    let shift = this.shown * 1.25; let slack = if this.stance(0) == 2 || this.stance(1) == 2 { 0.09 } else { 0.02 };
    // (In two colors, plaited)
    for k in 0..46 { let z = -4.5 + k * 0.2 + shift; solid_can(#{ x: sin(z * 2.2 + this.time * 2.0) * slack * max(1.0 - abs(z - shift) / 2.2, 0.0), y: 0.42, z: z, w: 0.15, h: 0.22, tilt: 90, turn: if k % 2 == 0 { 9 } else { -9 }, round: 0.05, color: if k % 2 == 0 { "#ffe9b0" } else { "#e8a95a" } }); }
    put_ball(0, 0.44, shift, 0.34, "#ff4f58"); for s in [-1, 1] { solid_block(#{ x: s * 0.24, y: 0.42, z: shift, w: 0.34, h: 0.06, d: 0.22, turn: s * 14, round: 0.02, color: "#ff4f58" }); }
    if this.phase == "fall" { let t = (this.time - this.fell_at - 0.5) / 0.7; if t > 0.0 && t < 1.0 { let a = this.vs_arena(); for k in 0..14 { let an = k * 0.4488; put_ball(sin(an) * (0.4 + t * 1.3), 0.1 + sin(t * 3.1416) * 1.2, cos(an) * (0.4 + t * 1.3), 0.26 * (1.0 - t * 0.5), a.puddle); } } }
}

// A side's three pads, at its own end
fn draw_pads(s) {
    let high = view_height(); let away = s == 1 && this.turned; let spin = if away { 180 } else { 0 }; let look = this.vs_look(s + 1); let h = 0.25; let y = if s == 0 { high - h - 0.02 } else { 0.02 };
    for k in 0..3 {
        let place = if away { 2 - k } else { k }; let x = 0.02 + place * 0.325; let w = 0.31; let hit = this.hit[s]; let age = this.time - hit[1]; let on = hit[0] == k && age < 0.18;
        let gold = this.gold == k && this.phase == "play";
        rect(x, y, w, h, 0.05, if gold { "star" } else { "#ffffff40" });
        rect(x + 0.01, y + 0.01, w - 0.02, h - 0.02, 0.042, if on { mix(look.color, "#ffffff", 0.4) } else { mix("night", look.color, 0.62) });
        let mid = x + w / 2.0; let up = if away { -1.0 } else { 1.0 }; let mid_y = y + h / 2.0;
        sign(call_sign(k), mid - 0.05, mid_y - up * 0.038 - 0.05, 0.1, 0.1, "light", spin);
        text(call_name(k), mid, mid_y + up * 0.042, 0.052, "light", spin);
        // What it beats
        text("beats", mid - up * 0.022, mid_y + up * 0.091, 0.03, "#ffffffb8", spin); sign(call_sign((k + 1) % 3), mid + up * 0.043 - 0.019, mid_y + up * 0.09 - 0.019, 0.038, 0.038, "star", spin);
    }
}
// The bar as lamps: small ones to tap along with, and a large one for the call. A ring closes on each as its beat comes
fn draw_lamps(s) {
    let high = view_height(); let n = this.build(); let two = this.vs_two(); let away = s == 1 && this.turned; let y = if s == 0 { high - 0.345 } else { 0.345 }; let beat = (this.time - this.zero) / this.long(); let quiet = this.vs_arena().quiet != ();
    let gap = 0.15; let left = 0.5 - n * gap / 2.0 - 0.02;
    rect(left - 0.085, y - 0.062, n * gap + 0.21, 0.124, 0.062, "shade");
    for i in 0..=n {
        let x = left + i * gap + if i == n { 0.025 } else { 0.0 }; if away { x = 1.0 - x; }
        let size = if i == n { 0.095 } else { 0.06 }; let t = this.taps[s][i]; let dark = quiet && i > 0 && t == ();
        let color = if t != () { if t[1] >= 0.75 { "good" } else if t[1] > 0.25 { "star" } else { "bad" } } else if beat > i + 0.4 { "#ffffff30" } else { "#ffffff70" };
        oval(x - size / 2.0, y - size / 2.0, size, size, color);
        if i == n { if t != () { sign(call_sign(t[0]), x - 0.028, y - 0.028, 0.056, 0.056, "light", if away { 180 } else { 0 }); } else { text("!", x, y + 0.002, 0.066, "ink", if away { 180 } else { 0 }); } }
        else if t != () { sign(call_sign(t[0]), x - 0.018, y - 0.018, 0.036, 0.036, "light", if away { 180 } else { 0 }); }
        let to = i - beat; if to > 0.0 && to < 1.0 && !dark { let r = size + to * 0.09; ring(x - r / 2.0, y - r / 2.0, r, r, 0.008, if i == n { "star" } else { "light" }); }
    }
}
// Words near a side's end, the right way up for it
fn tell_side(s, words, size, color) {
    let high = view_height(); let away = s == 1 && this.turned; let y = if s == 0 { high - 0.475 } else { 0.475 }; let fit = fits(words, 0.8, size); let w = words.len() * fit * 0.55 + 0.1;
    rect(0.5 - w / 2.0, y - fit * 0.8, w, fit * 1.6, 0.045, "shade"); text(words, 0.5, y + 0.002, fit, color, if away { 180 } else { 0 });
}
// What a side taps, in a bubble beside its first goo
fn draw_bubble(s) {
    let k = this.stance(s); if k < 0 || this.phase != "play" { return; }
    let out = if s == 0 { 1.0 } else { -1.0 }; let p = on_screen(0.95, 0.9, out * 2.05 + this.shown * 1.25); if p == () { return; }
    let away = s == 1 && this.turned; let won = this.result != () && this.result.side == s + 1; let size = if this.result != () { 0.125 } else { 0.1 };
    oval(p.x - size / 2.0, p.y - size / 2.0, size, size, if won { "star" } else { "light" }); sign(call_sign(k), p.x - size * 0.3, p.y - size * 0.3, size * 0.6, size * 0.6, if won { "ink" } else { this.vs_look(s + 1).color }, if away { 180 } else { 0 });
}

fn draw() {
    let a = this.vs_arena(); let n = this.vs.arena; let high = view_height(); let two = this.vs_two();
    look_at(this); sky(a.sky[0], a.sky[1]); sunlight(-0.4, 0.8, 0.35, a.sun ?? 0.88);
    make_place(n); solid_model("place" + n, #{});
    this.draw_crowd(a);
    if a.wind != () { let w = wind(this.bar); for k in 0..7 { let z = ((this.time * 2.4 * w + k * 1.7) % 11.0 + 11.0) % 11.0 - 5.5; solid_block(#{ x: 1.9 * if k % 2 == 0 { 1 } else { -1 }, y: 0.9 + (k % 3) * 0.3, z: z, w: 0.05, h: 0.05, d: 0.9, round: 0.02, color: fade("#ffffff", 0.75) }); } }
    this.draw_rope(); this.draw_team(1); this.draw_team(0);
    if this.vs.screen == "menu" || this.vs.screen == "pick" || this.vs.screen == "map" || this.vs.screen == "over" { this.draw_vs(); return; }
    if two { this.draw_pads(1); } else { this.draw_vs_sides(0.03, this.falls, 0); }
    this.draw_pads(0); draw_hold(this.hold_spot());
    if two { for s in 0..2 { for k in 0..2 { let x = if s == 0 { 0.86 + k * 0.07 } else { 0.86 + k * 0.07 }; let y = high / 2.0 + if s == 0 { 0.05 } else { -0.05 }; oval(x - 0.025, y - 0.025, 0.05, 0.05, if this.falls[s] > k { this.vs_look(s + 1).color } else { "shade" }); } } }
    if this.talking() { this.draw_vs(); return; }
    if this.phase == "play" { for s in 0..if two { 2 } else { 1 } { this.draw_lamps(s); } }
    this.draw_bubble(0); this.draw_bubble(1);
    let beat = (this.time - this.zero) / this.long();
    for s in 0..if two { 2 } else { 1 } {
        if this.phase == "fall" { this.tell_side(s, this.vs_look(this.fell).who + if this.vs_look(this.fell).who == "You" { " fall in!" } else { " falls in!" }, 0.075, "star"); }
        else if this.result != () && this.time - this.result.at < 1.5 * this.long() { this.tell_side(s, this.told(), 0.056, "star"); }
        else if this.bars == 0 && beat < 0.0 { this.tell_side(s, if this.falls[0] + this.falls[1] > 0 { "Next rope!" } else { a.says }, 0.056, "light"); }
        else if this.bars < 2 && beat >= 0.0 && beat < this.build() - 0.5 { this.tell_side(s, "Tap along", 0.056, "light"); }
        else if this.bars < 2 && beat >= 0.0 && beat <= this.build() + 0.2 { this.tell_side(s, "Now call!", 0.066, "star"); }
    }
    this.draw_vs();
}
fn told() {
    let r = this.result; let c = r.calls;
    if c[0] < 0 && c[1] < 0 { return "Nobody called"; }
    if r.side == 0 { return "Both " + ["heave", "dig in", "give slack"][c[0]] + if abs(r.by) > 0.02 { ", and grip decides" } else { "" }; }
    if c[2 - r.side] < 0 { return this.vs_does(3 - r.side, "missed the call", "missed the call"); }
    ["A heave pulls them along", "Digging in takes up the slack", "Slack! The heave topples"][c[r.side - 1]]
}
