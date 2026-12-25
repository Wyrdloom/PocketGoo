// Goo Beat. A tune in `content.tunes` is two parts, A and B, of four bars each, played A A B A B A. A bar is 16 letters (12 in a
// waltz), one for each sixteenth: a number is a step of the tune's scale, a dash holds the note before, and a dot is a rest.
// `bass`, `kick`, `snare`, and `hat` have an x, or an o for a soft one, where they play in every bar, and there's a chord a bar.
//
// `this.time` only goes up, and notes are handed over 0.3 seconds early with play_notes. A tune began at `this.zero`, so
// time - zero is how far it is. Whoever hears it `delay` seconds late also sees the drops that much later and is judged by it.

fn theme() { #{ button: "button", good: "good", star: "star", path: "path", shade: "#10203ad0" } }
fn journey() {
    let names = []; for t in content("tunes") { names.push(t.name); }
    #{ pages: content("pages"), each: 4, names: names, called: "Tune", wild: "Shower", more: "More rain!", low: 0.14 }
}
fn speeds() { [#{ name: "Calm", pace: 0.85, lead: 1.9 }, #{ name: "Lively", pace: 1.0, lead: 1.5 }, #{ name: "Wild", pace: 1.12, lead: 1.2 }] }
fn lane_x(lane) { (lane - 1) * 1.95 }
// How near a tap has to be, in seconds: right on it, and near enough
fn sharp() { 0.06 }
fn near() { 0.135 }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0,
        time: 0.0, zero: 0.0, step: 0, phase: "rest", tune: #{}, speed: 0, delay: 0.0, drops: [], from: 0, land: 0, resume: 0,
        sharp: 0, good: 0, missed: 0, stray: 0, streak: 0, most: 0, flow: 1.0, hop: [-9.0, -9.0, -9.0], went: ["", "", ""], pressed: (), seen: [], paused: false,
        won: 0, share: 0, bests: #{}, wait: 0.0, taps: [], next_click: 0, told_delay: ""
    };
    game.trek.screen = "map";
    game.tune = content("tunes")[0];
    game.tell("start");
    game
}

/* ---- Tunes ---- */

fn scale_of(name) { switch name { "major" => [0, 2, 4, 5, 7, 9, 11], "minor" => [0, 2, 3, 5, 7, 8, 10], "dorian" => [0, 2, 3, 5, 7, 9, 10], "penta" => [0, 2, 4, 7, 9], _ => [0, 3, 5, 7, 10] } }
// A step of a scale, 1 for its first, as half-steps
fn up_of(scale, n) { let i = n - 1; let many = scale.len(); scale[i % many] + 12 * (i / many) }
fn form() { [0, 0, 1, 0, 1, 0] }
fn bars() { form().len() * 4 }
fn step_long(tune, speed) { 15.0 / (tune.bpm * speeds()[speed].pace) }
// When a sixteenth is, in seconds from the start of the tune. A swing puts off every second eighth
fn step_at(tune, speed, step) { let late = if tune.swing > 0.0 && step % 4 >= 2 { tune.swing * 2.0 } else { 0.0 }; (step + late) * step_long(tune, speed) }
fn is_note(c) { c != "." && c != "-" }

// The drops of a tune at a speed: [when, which goo, 1 or 2 for gold, "" until it's judged]
fn drops_of(tune, speed) {
    let bar = tune.bar; let all = []; let last = [-9.0, -9.0, -9.0]; let was = 1; let many = 0; let every = [4, 2, 1][speed];
    for b in 0..bars() {
        let part = form()[b / 4];
        // High notes to the right, low ones to the left, by what this part reaches
        let low = 99; let high = 0;
        for l in tune.lines[part] { for i in 0..bar { let c = l.sub_string(i, 1); if is_note(c) { let n = parse_int(c); low = min(low, n); high = max(high, n); } } }
        let line = tune.lines[part][b % 4]; let end = -1; let kept = -1;
        for i in 0..bar { if is_note(line.sub_string(i, 1)) && i % every == 0 { end = i; } }
        for i in 0..bar {
            let c = line.sub_string(i, 1); let at = step_at(tune, speed, b * bar + i);
            if is_note(c) && i % every == 0 {
                let lane = limit((parse_int(c) - low) * 3 / max(high - low + 1, 1), 0, 2);
                // (One goo can't be tapped too fast, and none has all the fun)
                if at - last[lane] < 0.24 || (lane == was && many >= 3) { lane = if lane == 1 { if i % 8 < 4 { 0 } else { 2 } } else { 1 }; }
                if at - last[lane] < 0.24 { continue; }
                many = if lane == was { many + 1 } else { 0 };
                all.push([at, lane, if b % 4 == 3 && i == end { 2 } else { 1 }, ""]); last[lane] = at; was = lane; kept = i;
                // Two at once
                if i == 0 && (speed == 2 || (speed == 1 && b % 4 == 0 && b > 3)) { let other = if lane == 0 { 2 } else { 0 }; if at - last[other] > 0.24 { all.push([at, other, 1, ""]); last[other] = at; } }
            } else if speed == 2 && tune.kick.sub_string(i, 1) == "x" && c == "." && i % 2 == 0 && (kept < 0 || i - kept >= 4) && at - last[1] > 0.24 {
                all.push([at, 1, 1, ""]); last[1] = at; was = 1; kept = i;
            }
        }
    }
    all
}
// The notes of one sixteenth, `at` its moment
fn notes_of(tune, speed, step, at, flow) {
    let bar = tune.bar; let b = step / bar; let i = step % bar; let long = step_long(tune, speed); let notes = [];
    if b >= bars() {
        // One last chord
        if b == bars() && i == 0 {
            for n in [1, 3, 5, 8] { notes.push(#{ sound: tune.lead, at: at, up: tune.root + tune.up + up_of(scale_of(tune.mode), n), time: 1.6, loud: 0.6 }); }
            notes.push(#{ sound: "bass", at: at, up: tune.root - 24, time: 1.4 }); notes.push(#{ sound: "kick", at: at });
        }
        return notes;
    }
    let part = form()[b / 4]; let chord = tune.chords[part][b % 4]; let under = scale_of(tune.mode);
    for d in ["kick", "snare", "hat"] { let c = tune[d].sub_string(i, 1); if (c == "x" || c == "o") && (b > 0 || d != "snare") { notes.push(#{ sound: d, at: at, loud: if c == "x" { 1.0 } else { 0.5 } }); } }
    let low = up_of(under, chord); if low > 7 { low -= 12; }
    if tune.bass.sub_string(i, 1) == "x" { notes.push(#{ sound: "bass", at: at, up: tune.root + low - 12, time: long * 3.0 }); }
    if i == 0 { for n in [0, 2, 4] { let up = up_of(under, chord + n); if up > 12 { up -= 12; } notes.push(#{ sound: "pad", at: at, up: tune.root + up, time: long * bar }); } }
    let line = tune.lines[part][b % 4]; let c = line.sub_string(i, 1);
    if is_note(c) {
        let hold = 1; while i + hold < bar && line.sub_string(i + hold, 1) == "-" { hold += 1; }
        // (The tune sings out for whoever keeps time, and never goes quiet)
        notes.push(#{ sound: tune.lead, at: at, up: tune.root + tune.up + up_of(scale_of(tune.scale), parse_int(c)), time: max(long * hold * 1.6, 0.22), loud: 0.6 + flow * 0.45 });
    }
    notes
}

// A made tune: a short figure that comes back a little changed, over chords that go well together
fn make(plan) {
    let penta = plan.mode == "penta";
    let mode = if penta { ["major", "minor"][random(2)] } else { plan.mode };
    let scale = if penta { if mode == "major" { "penta" } else { "penta minor" } } else { mode };
    let sets = if mode == "major" { [[1, 5, 6, 4], [1, 4, 1, 5], [1, 6, 4, 5], [4, 5, 3, 6], [2, 5, 1, 1], [6, 4, 1, 5]] } else { [[1, 6, 7, 1], [1, 4, 1, 5], [1, 7, 6, 7], [4, 1, 5, 1], [6, 7, 1, 1], [1, 3, 4, 5]] };
    let a = random(sets.len()); let b = (a + 1 + random(sets.len() - 1)) % sets.len();
    let figures = ["x...x...x.x.x...", "x.x.x...x...x...", "x..x..x.x...x...", "x...x.x.x...x.x.", "x.x.x.x.x...x..."];
    if plan.hard > 0.5 { figures += ["x.x.x.x.x.xxx...", "x..x..x.x.x.x.x."]; }
    let lines = []; let f = random(figures.len());
    for part in 0..2 {
        let four = []; let shape = figures[(f + part * 2) % figures.len()]; let set = sets[[a, b][part]];
        let end = ["x...x...x.......", "x.x.x...x.......", "x.....x.x......."][random(3)];
        let moves = []; for i in 0..16 { moves.push(pick([-2, -1, -1, 1, 1, 2])); }
        for k in 0..4 {
            let home = limit(set[k] + (if set[k] < 3 { 2 } else { 0 }) + part * 2, 1, 8); if penta { home = limit(home * 5 / 7 + 1, 1, 8); }
            let n = home; let line = ""; let pattern = if k % 2 == 1 { end } else { shape }; let m = 0;
            for i in 0..16 {
                if pattern.sub_string(i, 1) != "x" { line += "."; continue; }
                line += "" + n; n += moves[m]; m += 1; if n > 9 { n -= 3; } if n < 1 { n += 3; }
            }
            four.push(line);
        }
        lines.push(four);
    }
    let words = content("words"); let beats = random(4);
    #{ name: words[0][random(12)] + " " + words[1][random(12)], scale: scale, mode: mode, root: random(10) - 2, bpm: plan.pace.round().to_int(), lead: plan.voice, up: if ["ding", "fiddle", "toot", "reed"].contains(plan.voice) { 0 } else { 12 }, land: random(3),
        chords: [sets[a], sets[b]], lines: lines, bass: ["x.....x.x.......", "x...x...x...x...", "..x...x...x...x.", "x..x..x........."][beats], kick: ["x.......x.......", "x.....x.x.......", "x...x...x...x...", "x..x....x..x...."][beats],
        snare: "....x.......x...", hat: pick(["x.x.x.x.x.x.x.x.", "..x...x...x...x.", "x...x...x...x..."]), bar: 16, swing: if random(4) == 0 { 0.3 } else { 0.0 }, color: pick(["#7fd8ff", "#ffb0d0", "#8fd160", "#c08fff", "#ffb52e", "#a8f0e0"]), says: "Fresh from the cloud" }
}

/* ---- Playing one ---- */

fn begin(n) {
    let tune = if n == 0 { make_level(6, today()) } else { make_level(n) };
    this.tune = tune; this.land = tune.land;
    this.sharp = 0; this.good = 0; this.missed = 0; this.stray = 0; this.streak = 0; this.most = 0; this.flow = 1.0; this.won = 0; this.share = 0; this.from = 0; this.paused = false; this.pressed = ();
    this.went = ["", "", ""];
    this.drops = drops_of(tune, this.speed);
    this.count_in(0);
    if n > 1 && n <= trek_last() && n == trek_first(trek_page(n)) { this.tell("page" + trek_page(n)); }
}
fn beat_long() { step_long(this.tune, this.speed) * 4.0 }
// Four clicks, and it plays from a bar
fn count_in(bar) {
    this.phase = "play"; this.resume = bar * this.tune.bar; this.step = this.resume - 16;
    this.zero = this.time + 0.5 - step_at(this.tune, this.speed, this.resume) + this.beat_long() * 4.0;
}
fn heard() { this.time - this.zero - this.delay }

fn on_frame(seconds) {
    this.time += seconds;
    if demo() {
        if this.auto == () { this.speed = 2; this.delay = 0.0; this.talk = []; }
        if this.demo_trek(seconds, 5, this.trek.screen == "end") { this.zero += if this.trek.screen == "play" && this.talking() { seconds } else { 0.0 }; return true; }
        // Every drop just as it lands
        let now = this.heard();
        for d in this.drops.extract(this.from, 4) { if d[3] == "" && d[0] <= now + 0.02 && this.phase == "play" { this.tap(d[1]); } }
    }
    if this.trek.screen == "delay" { this.click_on(); return true; }
    if this.trek.screen != "play" { return true; }
    if this.talk_frame(seconds) || this.paused { this.zero += seconds; return true; }
    if this.phase == "bow" { this.wait -= seconds; if this.wait <= 0.0 { this.ended(); } return true; }
    if this.phase != "play" { return true; }
    // Notes, a little before their moment
    let notes = []; let end = (bars() + 1) * this.tune.bar;
    for k in 0..40 {
        if this.step >= end { break; }
        let click = this.step < this.resume;
        let at = this.zero + if click { step_at(this.tune, this.speed, this.resume) - (this.resume - this.step) * step_long(this.tune, this.speed) } else { step_at(this.tune, this.speed, this.step) };
        if at > this.time + 0.3 { break; }
        if at > this.time - 0.08 {
            if click { if (this.resume - this.step) % 4 == 0 { notes.push(#{ sound: "click", at: at, up: if this.resume - this.step == 16 { 5 } else { 0 } }); } }
            else { notes += notes_of(this.tune, this.speed, this.step, at, this.flow); }
        }
        this.step += 1;
    }
    if notes.len() > 0 { play_notes(this.time, notes); }
    this.new_fingers();
    // Drops nobody tapped
    let now = this.heard();
    while this.from < this.drops.len() {
        let d = this.drops[this.from];
        if d[3] == "" {
            if d[0] >= now - near() { break; }
            this.drops[this.from][3] = "missed"; this.missed += 1; this.streak = 0; this.flow = max(this.flow - 0.34, 0.0); this.went[d[1]] = "missed";
        }
        this.from += 1;
    }
    if this.from >= this.drops.len() && now > step_at(this.tune, this.speed, bars() * this.tune.bar) { this.tune_over(); }
    true
}

// Taps of every finger but the first, which comes by on_press even when it's up again before the next frame
fn new_fingers() {
    let now = [];
    for f in fingers() {
        now.push(f.id);
        if this.seen.contains(f.id) { continue; }
        if this.pressed != () && distance(this.pressed[0], this.pressed[1], f.from_x, f.from_y) < 0.001 { continue; }
        this.tap_at(f.from_x, f.from_y);
    }
    this.seen = now; this.pressed = ();
}
fn tap_at(x, y) { if y > 0.15 { this.tap(limit((x * 3.0).to_int(), 0, 2)); } }

fn tap(lane) {
    if this.phase != "play" || this.paused || this.trek.screen != "play" { return; }
    this.hop[lane] = this.time; set_camera();
    let now = this.heard(); let best = -1; let off = 9.0;
    for i in this.from..this.drops.len() {
        let d = this.drops[i];
        if d[0] > now + 0.4 { break; }
        if d[1] != lane || d[3] != "" { continue; }
        if abs(now - d[0]) < abs(off) { off = now - d[0]; best = i; }
    }
    let x = lane_x(lane);
    if best < 0 || abs(off) > near() {
        // (Before the first drop anybody may warm up, and after the last one the crowd claps along)
        if now > this.drops[0][0] - 0.5 && this.from < this.drops.len() {
            this.stray += 1; this.streak = 0; this.went[lane] = "stray";
            if best >= 0 && off < 0.0 { rise_at("Early", x, 3.3, 0.0, 0.05, "light"); }
        }
        sound("early"); return;
    }
    let well = abs(off) <= sharp(); let gold = this.drops[best][2] == 2;
    this.drops[best][3] = if well { "sharp" } else { "good" }; this.went[lane] = this.drops[best][3];
    if well { this.sharp += 1; } else { this.good += 1; }
    this.streak += 1; this.most = max(this.most, this.streak); this.flow = min(this.flow + 0.25, 1.0);
    sound("drop"); let at = on_screen(x, 2.0, 0.0);
    if at != () { burst(at.x, at.y, if gold { "gold" } else { "#bfe8ff" }, if well { 14 } else { 7 }); }
    rise_at(if gold && well { "Golden!" } else if well { "Yes!" } else if off < 0.0 { "A bit early" } else { "A bit late" }, x, 3.3, 0.0, if well { 0.062 } else { 0.044 }, if gold { "gold" } else { "light" });
    if this.streak % 25 == 0 { rise("" + this.streak + " in a row!", 0.5, 0.42, 0.07, "star"); }
}
// How well it went, from 0 to 100: drops, with the golden ones twice, less a little for taps at nothing
fn how_well() {
    let all = 0.0; let got = 0.0;
    for d in this.drops { all += d[2]; if d[3] == "sharp" { got += d[2]; } else if d[3] == "good" { got += d[2] * 0.8; } }
    limit(((got - this.stray * 0.3) / max(all, 1.0) * 100.0).round().to_int(), 0, 100)
}
// How many tunes have had three stars at a speed
fn tunes_at(speed) { let n = 0; for i in 1..trek_last() + 1 { if (this.bests["" + i + " " + speed] ?? 0) >= 85 { n += 1; } } n }
fn best_key() { "" + this.trek.level + " " + this.speed }
fn tune_over() {
    this.share = this.how_well();
    this.won = if this.share >= 85 { 3 } else if this.share >= 60 { 2 } else { 1 };
    if this.trek.level > 0 && this.trek.level <= trek_last() { let k = this.best_key(); this.bests[k] = max(this.bests[k] ?? 0, this.share); }
    this.phase = "bow"; this.wait = 1.6;
    this.trek_won(this.won);
    if this.won > 1 { fireworks(["star", "hero", "left", "right"], 0.4); }
}
fn ended() { sound("win"); this.trek.screen = "end"; if this.trek.level == trek_last() { this.tell("end"); } }

fn pause() {
    // (With the last drop past there's only the last chord to come)
    if this.phase != "play" || this.from >= this.drops.len() { return; }
    sound("tap");
    if !this.paused { this.paused = true; return; }
    // It goes on from the bar it was in, after four clicks. What was tapped there already stays so
    this.paused = false;
    this.count_in(limit((this.heard() / step_long(this.tune, this.speed) / this.tune.bar).floor().to_int(), 0, bars() - 1));
}
// To the map, but never away from a tune that's as good as done
fn leave() { if this.phase != "play" || this.from >= this.drops.len() { return; } this.paused = false; this.phase = "rest"; this.open_trek(); }

/* ---- The delay between the sound and the picture ---- */

fn click_long() { 0.75 }
fn open_delay() { this.trek.screen = "delay"; this.taps = []; this.zero = this.time + 0.6; this.next_click = 0; this.told_delay = ""; }
fn click_on() {
    while this.zero + this.next_click * click_long() < this.time + 0.3 {
        play_notes(this.time, [#{ sound: "click", at: this.zero + this.next_click * click_long(), up: if this.next_click % 4 == 0 { 5 } else { 0 } }]);
        this.next_click += 1;
    }
}
fn delay_tap() {
    let off = this.time - this.zero; if off < -0.12 { return; }
    off = off % click_long(); if off > 0.6 { off -= click_long(); }
    this.hop[1] = this.time; this.told_delay = ""; this.taps.push(off);
    if this.taps.len() < 8 { return; }
    let all = this.taps; all.sort(|a, b| if a < b { -1 } else if a > b { 1 } else { 0 });
    this.taps = [];
    if all[6] - all[1] > 0.2 { this.told_delay = "Those were far apart. Once more?"; sound("early"); return; }
    this.set_delay((all[3] + all[4]) / 2.0); this.told_delay = "Got it!"; sound("win");
}
fn set_delay(to) { this.delay = limit((to * 100.0).round() / 100.0, 0.0, 0.5); }
fn delay_spots() {
    let h = view_height();
    [#{ id: "less", x: 0.08, y: h - 0.34, w: 0.2, h: 0.13, label: "10 milliseconds less" }, #{ id: "more", x: 0.72, y: h - 0.34, w: 0.2, h: 0.13, label: "10 milliseconds more" }, #{ id: "none", x: 0.08, y: h - 0.17, w: 0.4, h: 0.13, label: "No delay" }, #{ id: "done", x: 0.52, y: h - 0.17, w: 0.4, h: 0.13, label: "Done" }]
}

/* ---- Touch and keys ---- */

fn on_press(x, y) {
    if this.talking() { return false; }
    if this.trek.screen == "delay" { this.delay_tap(); return "keep"; }
    if this.trek.screen != "play" || this.phase != "play" || this.paused { return false; }
    this.pressed = [x, y]; this.tap_at(x, y); "keep"
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen == "delay" { if key == " " || key == "s" { this.delay_tap(); return "keep"; } return false; }
    if this.trek.screen == "end" { return this.trek_key(key); }
    if this.trek.screen != "play" { return false; }
    if this.paused && !["p", "m", " "].contains(key) { return false; }
    switch key {
        "ArrowLeft" | "a" => { this.tap(0); return "keep"; }
        "ArrowDown" | "ArrowUp" | "s" | "w" => { this.tap(1); return "keep"; }
        "ArrowRight" | "d" => { this.tap(2); return "keep"; }
        "p" | "m" | " " => { this.pause(); return "keep"; }
        _ => {}
    }
    false
}
fn extra_spots() {
    let y = view_height() - 0.305; let all = [];
    for i in 0..3 { all.push(#{ id: "speed" + i, x: 0.05 + i * 0.205, y: y, w: 0.195, h: 0.11, label: speeds()[i].name + (if i == this.speed { ", chosen" } else { "" }) + ", " + this.tunes_at(i) + " of " + trek_last() + " tunes with three stars" }); }
    all.push(#{ id: "delay", x: 0.68, y: y, w: 0.27, h: 0.11, label: "Set the delay of the sound" });
    all
}
fn pause_buttons() { [["pause", "Go on"], ["again", "Again"], ["leave", "Map"]] }
fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots() + this.extra_spots(); }
    if this.trek.screen == "delay" { return delay_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.paused { return card_spots(pause_buttons()); }
    if this.phase == "bow" { return []; }
    [#{ id: "pause", x: 0.03, y: 0.03, w: 0.12, h: 0.1, label: "Pause" }]
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    switch id {
        "pause" => { this.pause(); return "keep"; }
        "leave" => { this.leave(); return "keep"; }
        "delay" => { sound("tap"); this.open_delay(); return "keep"; }
        "less" => { sound("tap"); this.set_delay(this.delay - 0.01); return "keep"; }
        "more" => { sound("tap"); this.set_delay(this.delay + 0.01); return "keep"; }
        "none" => { sound("tap"); this.set_delay(0.0); this.told_delay = ""; this.taps = []; return "keep"; }
        "done" => { sound("tap"); this.trek.screen = "map"; return "keep"; }
        "speed0" | "speed1" | "speed2" => { sound("tap"); this.speed = parse_int(id.sub_string(5)); return "keep"; }
        _ => {}
    }
    this.trek_spot(id)
}
fn status() { "" }
fn finished() { false }
fn share() {
    if this.trek.screen != "end" { return ""; }
    let line = ""; for i in 0..3 { line += if i < this.won { "⭐" } else { "▫️" }; }
    "Goo Beat, " + (if this.trek.level == 0 { date_of(this.trek.day).name } else { this.tune.name }) + ", " + speeds()[this.speed].name + "\n" + line + " " + this.share + "% in time"
}

/* ---- Drawing ---- */

fn set_camera() { camera(0.0, 4.6, 14.0, 0.0, 3.9, 0.0, 25.0); }
fn looks() { [#{ color: "left", eyes: "one", wears: ["beanie"] }, #{ color: "hero", eyes: "round", wears: ["headphones"] }, #{ color: "right", eyes: "slits", wears: ["bow"] }] }
// From 1 on the beat down to 0 just before the next
fn pulse() {
    let playing = this.trek.screen == "play" && this.phase == "play"; let clicks = this.trek.screen == "delay";
    let at = if playing || clicks { this.heard() / if clicks { click_long() } else { this.beat_long() } } else { this.time / 0.62 };
    let part = 1.0 - (at - at.floor()); part * part
}

fn draw() {
    set_camera();
    let land = if this.on_map() { this.trek.page } else if this.trek.screen == "delay" { 0 } else { this.land };
    let beat = if this.paused { 0.0 } else { this.pulse() }; let joy = if this.trek.screen == "play" && this.phase == "play" { limit(this.streak / 24.0, 0.15, 1.0) } else { 0.6 };
    this.draw_place(land, beat, joy);
    if this.on_map() {
        if this.talking() { this.draw_talk(); return; }
        this.draw_trek(); this.draw_extras(); return;
    }
    if this.trek.screen == "delay" { this.draw_delay(); return; }
    this.draw_band(beat);
    if this.trek.screen == "end" {
        this.draw_trek_end(#{ title: [if demo() { "Played it!" } else { "You played it!" }, "Lovely rain!", "What a storm!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: "" + this.share + "% in time, " + this.most + " in a row" });
        this.draw_talk(); return;
    }
    if !this.talking() {
        if this.phase == "play" { this.draw_drops(); }
        this.draw_top();
        if this.paused { draw_card(#{ title: "A little rest", good: true, goo: "hero", mood: "sleepy", says: this.tune.name + ", " + speeds()[this.speed].name }, pause_buttons()); }
    }
    this.draw_talk();
}

fn draw_extras() {
    for s in this.extra_spots() {
        let mid = s.x + s.w / 2.0;
        if s.id == "delay" { rect(s.x, s.y, s.w, s.h, 0.045, paint("shade")); text("Delay", mid, s.y + 0.04, 0.044, paint("light")); text("" + (this.delay * 1000.0).round().to_int() + " ms", mid, s.y + 0.082, 0.034, "star"); continue; }
        let i = parse_int(s.id.sub_string(5)); let on = i == this.speed;
        rect(s.x, s.y, s.w, s.h, 0.045, if on { "star" } else { paint("shade") }); text(speeds()[i].name, mid, s.y + 0.04, 0.044, if on { "ink" } else { paint("light") });
        // (Each speed has three stars of its own to win for every tune)
        sign("star", mid - 0.068, s.y + 0.063, 0.036, 0.036, if on { "ink" } else { "star" }); text("" + this.tunes_at(i) + "/" + trek_last(), mid + 0.018, s.y + 0.082, 0.034, if on { "ink" } else { paint("light") });
    }
}
fn draw_top() {
    rect(0.03, 0.03, 0.12, 0.1, 0.035, paint("shade")); for i in 0..2 { rect(0.068 + i * 0.026, 0.056, 0.014, 0.048, 0.004, paint("light")); }
    rect(0.17, 0.037, 0.5, 0.085, 0.042, paint("shade")); text(this.tune.name, 0.42, 0.07, fits(this.tune.name, 0.45, 0.046), paint("light"));
    let part = limit(this.heard() / step_at(this.tune, this.speed, bars() * this.tune.bar), 0.0, 1.0);
    rect(0.2, 0.101, 0.44, 0.01, 0.005, "#ffffff33"); if part > 0.02 { rect(0.2, 0.101, 0.44 * part, 0.01, 0.005, "star"); }
    badge("star", "star", "" + this.streak, 0.7, 0.037, 0.27);
    // Counting in
    let left = (step_at(this.tune, this.speed, this.resume) - this.heard()) / this.beat_long();
    if this.phase == "play" && left > 0.0 && !this.paused { let n = left.ceiling().to_int(); if n <= 4 { text_on_scene("" + n, 0.5, 0.5, 0.2 + 0.06 * (left - left.floor()), "light"); } text_on_scene(this.tune.says, 0.5, 0.68, 0.055, "light"); }
}

fn draw_band(beat) {
    let looks = looks();
    for i in 0..3 {
        let x = lane_x(i); let since = this.time - this.hop[i]; let squash = if since < 0.22 { sin(since / 0.22 * 3.1416) } else { 0.0 };
        // A pad with a rim that lights when its goo is tapped
        solid_can(#{ x: x, y: 0.12, z: 0.0, w: 1.9, h: 0.24, round: 0.1, color: mix(["#c86a3a", "#2a62b8", "#2f8f5f"][i], "light", squash * 0.6) }); solid_can(#{ x: x, y: 0.27, z: 0.0, w: 1.6, h: 0.1, round: 0.04, color: ["#ffb48a", "#8fc4ff", "#9ae8bc"][i], look: if squash > 0.1 { "glow" } else { "plain" } });
        let mood = if this.trek.screen == "end" || this.phase == "bow" { "joy" } else if since < 0.5 { switch this.went[i] { "sharp" => "joy", "good" => "happy", _ => "surprised" } } else if this.flow < 0.3 { "worried" } else { "happy" };
        solid_goo(#{ name: "band " + i, x: x, y: 0.32, z: 0.0, w: 1.5 * (1.0 + squash * 0.16 + beat * 0.03), h: 1.5 * (1.0 - squash * 0.24 - beat * 0.04), d: 1.5, color: looks[i].color, eyes: looks[i].eyes, wears: looks[i].wears, mood: mood });
    }
}
fn draw_drops() {
    let now = this.heard(); let ahead = speeds()[this.speed].lead; let top = 9.4; let head = 1.95;
    // A thread for each goo's drops to come down by
    for i in 0..3 { solid_can(#{ x: lane_x(i), y: 5.9, z: -0.25, w: 0.035, h: 7.6, color: fade("#ffffff", 0.35) }); }
    let nearest = [9.0, 9.0, 9.0];
    for k in this.from..this.drops.len() {
        let d = this.drops[k]; let left = d[0] - now;
        if left > ahead { break; }
        if d[3] != "" { continue; }
        let y = head + left / ahead * (top - head); let x = lane_x(d[1]); let gold = d[2] == 2;
        if left < nearest[d[1]] { nearest[d[1]] = left; }
        let color = if gold { "gold" } else { ["#ffc09a", "#9ad4ff", "#a8f0c8"][d[1]] };
        let s = if gold { 0.86 } else { 0.68 };
        solid_ball(#{ x: x, y: y + s * 0.36, z: 0.0, w: s, h: s, d: s, color: color, glow: 0.7 }); solid_can(#{ x: x, y: y + s * 1.0, z: 0.0, w: s * 0.72, h: s * 0.74, top: 0, color: color, glow: 0.7 });
        if gold { solid_star(#{ x: x, y: y + s * 0.4, z: 0.5, size: 0.5, d: 0.12, color: "#ffffff", look: "glow" }); }
    }
    // Rings that close on each goo, for whoever plays without the sound
    for i in 0..3 {
        let at = on_screen(lane_x(i), 1.1, 0.4); let own = 0.125;
        ring(at.x - own, at.y - own, own * 2.0, own * 2.0, 0.006, "#ffffff70");
        let left = nearest[i]; if left > 0.7 { continue; }
        let r = own + max(left, 0.0) * 0.17; let on = abs(left) <= sharp();
        ring(at.x - r, at.y - r, r * 2.0, r * 2.0, if on { 0.016 } else { 0.009 }, if on { "star" } else { fade("light", 1.0 - max(left, 0.0) * 1.1) });
    }
}
fn draw_delay() {
    rect(0.06, 0.06, 0.88, 0.36, 0.05, paint("shade"));
    text("When do you hear it?", 0.5, 0.125, 0.062, "light"); text("Tap along with the clicks, eight times.", 0.5, 0.205, 0.043, "light"); text("With the sound off, choose No delay.", 0.5, 0.262, 0.043, "light");
    if this.told_delay == "" { for i in 0..8 { plain_oval(0.29 + i * 0.054, 0.335, 0.032, 0.032, if i < this.taps.len() { "star" } else { "#ffffff44" }); } } else { text(this.told_delay, 0.5, 0.35, 0.05, "star"); }
    let since = this.time - this.hop[1]; let squash = if since < 0.22 { sin(since / 0.22 * 3.1416) } else { 0.0 };
    solid_can(#{ x: 0.0, y: 1.4, z: 0.0, w: 2.4, h: 0.4, round: 0.12, color: "#2a62b8" }); solid_can(#{ x: 0.0, y: 0.6, z: 0.0, w: 0.9, h: 1.4, color: "#8fc4ff" });
    solid_goo(#{ name: "ear", x: 0.0, y: 1.6, z: 0.0, w: 2.0 * (1.0 + squash * 0.16), h: 2.0 * (1.0 - squash * 0.24), d: 2.0, color: "hero", wears: ["headphones"], mood: "happy" });
    for s in delay_spots() {
        switch s.id { "less" => draw_button(s, "-", "#5a6a9a", true), "more" => draw_button(s, "+", "#5a6a9a", true), "none" => draw_button(s, "No delay", "#5a6a9a", true), _ => draw_button(s, "Done") }
        if s.id == "less" { rect(0.31, s.y + 0.005, 0.38, 0.12, 0.04, paint("shade")); text("" + (this.delay * 1000.0).round().to_int() + " ms", 0.5, s.y + 0.067, 0.07, "light"); }
    }
    if this.told_delay != "" {
        // The drop lands as it will in a tune, to compare with the click
        let part = (this.time - this.zero - this.delay) / click_long(); part -= part.floor(); solid_ball(#{ x: 0.0, y: 3.8 + (1.0 - part) * 2.0, z: 0.0, size: 0.7, color: "#9ad4ff", glow: 0.35 });
    }
}

/* ---- Three places it rains ---- */

fn draw_place(land, beat, joy) {
    let top = ["#24507a", "#241a4a", "#5a8fe0"][land]; let low = ["#7ac0c8", "#8a4a8a", "#ffd0dc"][land];
    sky(top, low); haze(low, 24, 70); sunlight(-0.35, 0.8, 0.55, [0.95, 0.85, 1.05][land]);
    let name = "place " + land;
    if model(name) { build_place(land); end_model(); }
    solid_model(name, #{ x: 0.0, y: 0.0, z: 0.0 });
    if land == 0 { solid_block(#{ x: 0.0, y: -0.42, z: -14.0, w: 70.0, h: 0.6, d: 50.0, color: "#3a9ab0", look: "water", flow: this.time * 0.3 }); }
    // Lights that beat along with the music, higher where it's going well
    for i in 0..9 {
        let a = i - 4; let x = a * 1.7; let z = -7.0 - abs(a) * 0.5; let up = (0.35 + 0.65 * abs(sin(i * 2.4 + this.time * 0.9))) * joy * (0.35 + beat * 0.65);
        let c = ["#ff8ab0", "#ffd23f", "#8fe0ff", "#a8f0a0"][i % 4];
        switch land {
            0 => { solid_stalk(#{ x: x, y: 0.0, z: z, w: 0.26, h: 1.0 + up * 2.4, top: 0.7, color: "#dff0e0" }); solid_ball(#{ x: x, y: 1.0 + up * 2.4, z: z, w: 1.3 + beat * 0.12, h: 0.8, d: 1.3, color: c, look: "glow" }); }
            1 => { solid_ball(#{ x: x, y: 4.4 + up * 1.8, z: z, w: 0.95, h: 1.1 + beat * 0.12, d: 0.95, color: c, look: "glow" }); for s in [-1, 1] { solid_can(#{ x: x, y: 4.4 + up * 1.8 + s * 0.55, z: z, w: 0.45, h: 0.14, color: "#ffd23f" }); } }
            _ => { solid_star(#{ x: x, y: 2.6 + up * 3.2, z: z, size: 0.95 + beat * 0.2, d: 0.26, roll: wave(0.6, i) * 16.0, color: c, look: "glow" }); }
        }
    }
    // The crowd: the better it goes, the more of them dance
    for i in 0..8 {
        let side = if i % 2 == 0 { -1.0 } else { 1.0 }; let row = i / 2; let dance = joy * 9.0 > i + 0.5;
        solid_goo(#{ name: "crowd " + i, x: side * (3.0 + row * 0.75), y: 0.1 + if dance { beat * 0.55 } else { 0.0 }, z: -3.0 - row * 1.5, size: 1.15, color: ["#ffb45c", "#c08fff", "#ff8ab0", "#5fd0b0", "#ffd23f", "#8fb4ff", "#a8e060", "#ff9a7a"][i], eyes: ["round", "slits", "one"][i % 3], turn: -side * 24.0 + if dance { wave(1.2, i) * 14.0 } else { 0.0 }, mood: if dance { "joy" } else { "happy" }, wears: if i % 3 == 0 { ["sprout"] } else if i % 4 == 1 { ["scarf"] } else { [] } });
    }
    // The cloud they play for, and her rain
    let cy = 8.5 + wave(0.25, 1) * 0.12;
    for q in [[-2.5, -0.15, 1.7], [-1.7, 0.1, 2.3], [-0.7, 0.4, 2.7], [0.8, 0.35, 2.6], [1.8, 0.05, 2.2], [2.6, -0.2, 1.5], [-1.2, -0.45, 1.7], [0.1, -0.5, 1.9], [1.3, -0.45, 1.6]] { solid_ball(#{ x: q[0], y: cy + q[1] + beat * 0.06, z: -6.0, w: q[2], h: q[2] * 0.72, d: 1.8, color: ["#dfe9f4", "#b8a8e0", "#ffffff"][land] }); }
    for i in 0..14 { let f = (luck(i * 7) + this.time * (0.7 + luck(i) * 0.3)) % 1.0; solid_ball(#{ x: (luck(i * 3 + 1) - 0.5) * 13.0, y: 9.0 - f * 9.0, z: -4.0 - luck(i * 5) * 5.0, w: 0.05, h: 0.45, d: 0.05, color: fade("#dff4ff", 0.6) }); }
}
fn build_place(land) {
    switch land {
        0 => {
            solid_block(#{ x: 0.0, y: -0.2, z: 0.6, w: 7.6, h: 0.4, d: 3.4, round: 0.18, color: "#6fb85a", look: "grass" });
            for i in 0..10 { let a = i * 2.4; let x = sin(a) * (4.0 + i * 0.5); let z = -5.0 - i * 1.1; solid_can(#{ x: x, y: -0.06, z: z, w: 1.5 + (i % 3) * 0.4, h: 0.1, color: "#4fa860" }); if i % 3 == 0 { solid_ball(#{ x: x + 0.3, y: 0.16, z: z, w: 0.5, h: 0.4, d: 0.5, color: "#ffb0d0" }); } }
            for q in [[-9.0, -16.0, 4.6], [9.4, -17.0, 5.4], [-6.0, -22.0, 5.0], [5.4, -23.0, 4.4]] { solid_tree(#{ x: q[0], y: -0.2, z: q[1], w: q[2], h: q[2] * 1.4, color: "#3f9a62", trunk: "#7a5a4a", seed: (q[2] * 10.0).to_int() }); }
            for i in 0..4 { solid_ball(#{ x: -21.0 + i * 14.0, y: -3.0, z: -34.0, w: 22.0, h: 12.0 + (i % 2) * 4.0, d: 10.0, color: "#4f9a80", look: "grass" }); }
        }
        1 => {
            solid_block(#{ x: 0.0, y: -0.5, z: -10.0, w: 60.0, h: 1.0, d: 40.0, color: "#4a3a78" });
            for i in 0..24 { solid_can(#{ x: ((i * 7) % 13) - 6.0, y: 0.01, z: 1.5 - (i / 6) * 2.6, w: 1.5, h: 0.05, color: "#5a4a90" }); }
            for s in [-1, 1] { for k in 0..3 {
                // Stalls with striped roofs
                let x = s * (5.6 + k * 0.5); let z = -6.5 - k * 4.2; let c = [["#ff6f91", "#5fc8ff", "#ffb52e"][k], "#fff6fb"];
                solid_block(#{ x: x, y: 0.8, z: z, w: 3.0, h: 1.6, d: 1.6, round: 0.08, color: "#7a5ab0" });
                for j in 0..5 { solid_block(#{ x: x - 1.36 + j * 0.68, y: 3.5, z: z + 0.2, w: 0.68, h: 0.16, d: 2.6, tilt: 18, color: c[j % 2] }); }
                for t in [-1, 1] { solid_can(#{ x: x + t * 1.4, y: 1.9, z: z + 0.7, w: 0.12, h: 3.2, color: "#ffd9a0" }); }
                for j in 0..3 { solid_ball(#{ x: x - 0.8 + j * 0.8, y: 1.85, z: z + 0.3, size: 0.5, color: ["#ffd23f", "#8fe0a0", "#ff9ab8"][(j + k) % 3] }); }
            } }
            for i in 0..7 {
                let tall = i * 3 % 4; solid_block(#{ x: -15.0 + i * 5.0, y: 3.0 + tall, z: -26.0, w: 4.2, h: 8.0 + tall * 2.0, d: 3.0, round: 0.1, color: ["#4a3486", "#3c2c74", "#543a8a"][i % 3] });
                // (Rows of windows, some of them lit, a ledge between floors, and a roof: a point, a dome, or a flat one with a tank)
                let x = -15.0 + i * 5.0; let high = 7.0 + tall * 2.0;
                for r in 0..3 + tall { let y = 1.4 + r * 1.9; if y > high - 0.8 { break; } solid_block(#{ x: x, y: y - 0.85, z: -24.45, w: 4.35, h: 0.12, d: 0.3, color: "#6a50a8" }); for j in 0..3 { let lit = luck(i * 13 + r * 5 + j) < 0.6; solid_block(#{ x: x - 1.25 + j * 1.25, y: y, z: -24.46, w: 0.82, h: 1.12, d: 0.1, round: 0.04, color: "#7a62b8" }); solid_block(#{ x: x - 1.25 + j * 1.25, y: y, z: -24.4, w: 0.62, h: 0.92, d: 0.1, color: if lit { ["#ffd98a", "#ffc46a", "#ffe9b8"][(i + j + r) % 3] } else { "#2a1e56" }, look: if lit { "glow" } else { "plain" } }); } }
                solid_block(#{ x: x, y: high + 0.1, z: -25.8, w: 4.7, h: 0.4, d: 3.4, round: 0.08, color: "#8a6cc8" });
                switch i % 3 { 0 => { solid_can(#{ x: x, y: high + 1.5, z: -26.0, w: 5.2, h: 2.5, top: 0, sides: 6, turn: 30, color: "#b0487e" }); } 1 => { solid_ball(#{ x: x, y: high + 0.3, z: -26.0, w: 3.6, h: 3.2, d: 3.0, color: "#3f7fb0" }); solid_can(#{ x: x, y: high + 2.3, z: -26.0, w: 0.16, h: 1.2, color: "#ffd23f" }); } _ => { for t in [-0.6, 0.6] { solid_can(#{ x: x + t, y: high + 0.7, z: -26.0, w: 0.16, h: 1.0, color: "#8a6cc8" }); } solid_can(#{ x: x, y: high + 1.7, z: -26.0, w: 1.9, h: 1.3, round: 0.1, color: "#6a50a8" }); solid_can(#{ x: x, y: high + 2.7, z: -26.0, w: 2.1, h: 0.8, top: 0, color: "#b0487e" }); } }
            }
        }
        _ => {
            for i in 0..16 { solid_ball(#{ x: ((i * 5) % 17) - 8.0, y: -1.1 + (i % 3) * 0.12, z: 2.0 - i * 1.3, w: 6.5, h: 2.3, d: 4.6, color: ["#ffffff", "#f2ecff", "#ffeef4"][i % 3] }); }
            for q in [[-8.0, 5.0, -20.0, 5.0], [8.6, 7.0, -24.0, 6.0], [-4.0, 9.6, -30.0, 5.0]] { for j in 0..3 { solid_ball(#{ x: q[0] + (j - 1) * q[3] * 0.34, y: q[1] + (j % 2) * 0.6, z: q[2], w: q[3] * 0.6, h: q[3] * 0.36, d: 2.0, color: "#ffffff" }); } }
            for i in 0..7 { for k in 0..12 { let a = -1.45 + k * 0.264; let r = 15.0 - i * 0.62; solid_ball(#{ x: sin(a) * r, y: cos(a) * r - 4.0, z: -34.0, w: 4.0, h: 0.62, d: 0.4, roll: a * 57.2958, color: ["#ff8a8a", "#ffb46a", "#ffe27a", "#9ae89a", "#8ad4ff", "#9aa4ff", "#d0a0ff"][i] }); } }
        }
    }
}
