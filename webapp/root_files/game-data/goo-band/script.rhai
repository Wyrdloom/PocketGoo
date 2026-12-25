// Goo Band. A song is up to four `parts`, each eight places on the stage with who's there and which of their three loops
// (riffs) they play. A loop is a word of 32 letters, one for each sixteenth of two bars: a dot is a rest, x and o are loud
// and soft, and a number is a step of the chord or of the scale. The mood gives one chord to each bar, and every number is
// bent to fit it, so nothing chosen can ever sound wrong.
//
// Notes are handed over 0.3 seconds early with play_notes: `next` is the next sixteenth, and `zero` when number 0 was.

fn theme() { #{ button: "button", panel: "panel", shade: "shade" } }

fn start(puzzle) {
    let game = #{
        time: 0.0, zero: 0.4, next: 0, playing: true, whole: false, part: 0, ahead: [], changed: 0,
        mood: "sunny", pace: 1, parts: [], picked: -1, tab: 0, hits: [], beat: -1,
        have: ["thud", "tisk", "grumbo", "puff", "toot"], moods: ["sunny"], met: 0, wish: (), party: 0.0, card: "",
        songs: [], page: 0, before: "", visit: false,
        note: "", note_time: 0.0, talk: [], told: [], said: 0, quiet: 0.0
    };
    for p in 0..4 { game.parts.push(empty_part()); }
    for i in 0..8 { game.hits.push(-9.0); }
    game.wish = content("wishes")[0];
    game.tell("start");
    game
}
fn empty_part() { let all = []; for i in 0..8 { all.push(#{ id: "", riff: 0 }); } all }

fn member(id) { member_in(content("members"), id) }
// (Where many are looked up at once, the list is only fetched once)
fn member_in(all, id) { for m in all { if m.id == id { return m; } } () }
fn mood_named(id) { for m in content("moods") { if m.id == id { return m; } } () }
fn place_of(list, id) { for i in 0..list.len() { if list[i] == id { return i; } } -1 }

/* ---- Music ---- */

fn step_time() { 15.0 / (mood_named(this.mood).speed * [0.84, 1.0, 1.18][this.pace]) }

// How many half-steps above C a letter of a loop is, over a chord, the first of whose notes is its root
fn tone(plays, letter, chord) {
    let n = parse_int(letter);
    if plays == "arp" {
        let root = if chord[0] > 7 { chord[0] - 12 } else { chord[0] };
        return root + (chord[n % 3] - chord[0] + 12) % 12 + n / 3 * 12;
    }
    // A tune walks on five steps that never clash, and gives way to the chord where one would
    let up = [0, 2, 4, 7, 9][n % 5];
    for c in chord { let apart = (up - c + 18) % 12 - 6; if apart == 1 || apart == -1 { up -= apart; break; } }
    up + n / 5 * 12
}

fn add_notes(notes, step) {
    let mood = mood_named(this.mood);
    let len = this.step_time();
    let bar = step / 16;
    let chord = content("chords")[mood.chords[bar % 4]];
    let at = this.zero + step * len + if step % 2 == 1 { len * mood.swing } else { 0.0 };
    for who in this.parts[this.sounding()] {
        if who.id == "" { continue; }
        let m = member(who.id);
        let riff = m.riffs[who.riff];
        let here = step % 32;
        let letter = riff[here].to_string();
        if letter == "." { continue; }
        if m.plays == "beat" { notes.push(#{ sound: m.id, at: at, loud: if letter == "x" { 1.0 } else { 0.5 } }); continue; }
        // It lasts until its next note, or the next chord
        let long = 1;
        while long < m.long && here + long < 32 && riff[here + long] == '.' && (here + long) % 16 != 0 { long += 1; }
        let time = max(long * len * 0.97, 0.12);
        if m.plays == "chord" { for c in chord { notes.push(#{ sound: m.id, at: at, time: time, up: (if c > 7 { c - 12 } else { c }) + m.up + mood.key }); } }
        else { notes.push(#{ sound: m.id, at: at, time: time, up: tone(m.plays, letter, chord) + m.up + mood.key }); }
    }
    notes
}
// The part that's being handed over now: a moment ahead of the one that's heard
fn sounding() { if this.ahead.is_empty() { this.part } else { this.ahead[this.ahead.len() - 1][1] } }

fn next_part(p) { for i in 1..5 { let n = (p + i) % 4; if this.filled(n) > 0 { return n; } } p }
fn filled(p) { let n = 0; for who in this.parts[p] { if who.id != "" { n += 1; } } n }

fn on_frame(seconds) {
    this.time += seconds;
    let talking = this.talk_frame(seconds);
    if !talking { this.note_frame(seconds); }
    if this.party > 0.0 { this.party -= seconds; if this.party <= 0.0 { this.next_wish(); } }
    if !this.playing { return talking || this.note_time > 0.0 || this.party > 0.0; }
    let len = this.step_time();
    // (After a long stop, such as a page left open, it goes on from the next bar)
    if this.time - (this.zero + this.next * len) > 1.0 { this.zero = this.time + 0.1 - this.next * len; }
    let notes = [];
    while this.zero + this.next * len < this.time + 0.3 {
        if this.next % 64 == 0 && this.whole && this.next > 0 { this.ahead.push([this.zero + this.next * len, this.next_part(this.sounding())]); }
        notes = this.add_notes(notes, this.next);
        this.next += 1;
    }
    play_notes(this.time, notes);
    while !this.ahead.is_empty() && this.ahead[0][0] <= this.time { this.part = this.ahead[0][1]; this.ahead.remove(0); this.picked = -1; this.changed = this.next - 12; }
    // What's heard right now: who hops, and which lamp is lit
    let now = ((this.time - this.zero) / len).floor().to_int();
    if now != this.beat && now >= 0 {
        this.beat = now;
        for i in 0..8 { let who = this.parts[this.part][i]; if who.id != "" && member(who.id).riffs[who.riff][now % 32] != '.' { this.hits[i] = this.time; } }
        // A wish is met once it's been heard for about a bar
        if now % 4 == 0 && now - this.changed >= 12 && this.party <= 0.0 && !talking && this.talk.is_empty() && this.is_met() { this.grant(); }
    }
    true
}

// Starts the song over at a bar, now
fn from_top(step) { this.next = step; this.zero = this.time + 0.08 - step * this.step_time(); this.ahead = []; this.beat = -1; this.changed = step; }
// Something about who plays is different: the wish listens from here
fn touched() { this.changed = max(this.beat, 0); this.visit = this.visit && this.before != ""; }

/* ---- Wishes ---- */

fn count_kind(kind) { let n = 0; for who in this.parts[this.part] { if who.id != "" && who.id in this.have && member(who.id).kind == kind { n += 1; } } n }
fn is_need(need) {
    let what = need[0]; let n = need[1];
    switch what {
        "mood" => this.mood == n,
        "who" => { for who in this.parts[this.part] { if who.id == n { return true; } } false }
        "all" => this.filled(this.part) == n,
        "parts" => { let have = 0; for p in 0..4 { if this.filled(p) > 0 { have += 1; } } have >= n }
        _ => if n == 0 { this.count_kind(what) == 0 } else { this.count_kind(what) >= n }
    }
}
fn is_met() { if this.filled(this.part) == 0 { return false; } for need in this.wish.needs { if !this.is_need(need) { return false; } } true }
fn need_words(need) {
    let what = need[0]; let n = need[1];
    switch what {
        "mood" => mood_named(n).name + " mood", "who" => member(n).name, "all" => if n == 1 { "Just 1" } else if n == 8 { "All 8" } else { "" + n + " in all" }, "parts" => counted(n, "part"),
        _ => { let name = ""; for k in content("kinds") { if k[0] == what { name = k[1]; } } if n == 0 { "No " + name } else { "" + n + " " + name } }
    }
}

fn grant() {
    this.met += 1;
    this.party = 4.0;
    let g = this.wish.gives;
    this.card = this.wish.thanks;
    if g.starts_with("mood ") { this.moods.push(g.sub_string(5)); this.say_so("A new mood: " + mood_named(g.sub_string(5)).name + "!"); }
    else if g != "" { this.have.push(g); this.say_so(member(g).name + " joins the band!"); }
    else { this.say_so("Wish " + this.met + " met!"); }
    sound("yes");
    fireworks(["gold", "#ff86b8", "#7fd8f0", "light"], 0.45);
}
fn next_wish() {
    this.card = "";
    this.wish = if this.met < content("wishes").len() { content("wishes")[this.met] } else { this.new_wish() };
    if this.met == 12 { this.tell("half"); }
    if this.met == content("wishes").len() { this.tell("king"); }
}
// After the last of the story's wishes there's always another
fn new_wish() {
    let old = pick(content("wishes"));
    let most = #{ beat: 3, low: 2, chord: 2, tune: 3, sparkle: 2, voice: 2 };
    let kinds = shuffled(["beat", "low", "chord", "tune", "sparkle", "voice"]);
    let needs = [[kinds[0], 1 + random(most[kinds[0]])], [kinds[1], random(2)]];
    switch random(3) { 0 => needs.push(["mood", pick(content("moods")).id]), 1 => needs.push(["parts", 2 + random(3)]), _ => needs.push(["all", needs[0][1] + needs[1][1] + 1 + random(3)]) }
    #{ who: old.who, color: old.color, wears: old.wears, says: pick(content("asks")), needs: needs, gives: "", thanks: pick(content("thanks")) }
}

/* ---- Songs, as a code of letters and digits ---- */

fn letters() { "0123456789abcdefghijklmnopqrstuvwxyz" }
fn code() {
    let out = letters().sub_string(place_of(content("moods").map(|m| m.id), this.mood), 1) + this.pace;
    let ids = content("members").map(|m| m.id);
    let some = false;
    for p in this.parts { for who in p { let n = if who.id == "" { 0 } else { some = true; 1 + place_of(ids, who.id) * 3 + who.riff }; out += letters().sub_string(n / 36, 1) + letters().sub_string(n % 36, 1); } }
    if some { out } else { "" }
}
// The song a code stands for, or () when it's no song. Anybody can write one, so each letter is checked
fn read_code(code) {
    if code.len() != 66 { return (); }
    let numbers = [];
    for l in code { let n = letters().index_of(l); if n < 0 { return (); } numbers.push(n); }
    let moods = content("moods"); let all = content("members");
    if numbers[0] >= moods.len() || numbers[1] > 2 { return (); }
    let parts = []; let some = false;
    for p in 0..4 {
        let part = empty_part(); let seen = [];
        for i in 0..8 {
            let n = numbers[2 + (p * 8 + i) * 2] * 36 + numbers[3 + (p * 8 + i) * 2];
            if n == 0 { continue; }
            if n > all.len() * 3 { return (); }
            let id = all[(n - 1) / 3].id;
            if id in seen { return (); }
            seen.push(id); some = true;
            part[i] = #{ id: id, riff: (n - 1) % 3 };
        }
        parts.push(part);
    }
    if some { #{ mood: moods[numbers[0]].id, pace: numbers[1], parts: parts } } else { () }
}
fn put_on(song) {
    this.mood = song.mood; this.pace = song.pace; this.parts = song.parts;
    this.part = 0; this.picked = -1;
    if this.filled(0) == 0 { this.part = this.next_part(0); }
    let parts = 0; for p in 0..4 { if this.filled(p) > 0 { parts += 1; } }
    this.whole = parts > 1; this.playing = true;
    this.from_top(0);
}
fn song_name(code) {
    let n = 7; for l in code { n = (n * 31 + l.to_int()) % 1000003; }
    let w = content("words");
    w[0][n % 20] + " " + w[1][n / 20 % 20] + " " + w[2][n / 400 % 8]
}
fn link() { this.code() }
fn open_link(code) {
    let song = read_code(code);
    if song == () { return false; }
    // (The player's own song waits in Songs)
    let mine = this.code();
    if mine != "" && mine != code { this.before = mine; }
    this.talk = []; this.visit = true; this.tab = 4;
    this.put_on(song);
    this.say_so("Somebody sent you this song!");
    "keep"
}
fn share() { let c = this.code(); if c == "" { "" } else { "Listen to \"" + song_name(c) + ",\" a song I made with my Goo Band!" } }

/* ---- What can be pressed ---- */

fn tabs() { ["Beats", "Tunes", "Bells", "Mood", "Songs"] }
// Who's on a page of the band
fn page_of(tab) { let kinds = [["beat", "low"], ["chord", "tune"], ["sparkle", "voice"]][tab]; let all = []; for m in content("members") { if m.kind in kinds { all.push(m); } } all }

// How much there is on each side of the view, in views, when it's enough to use, as on a phone held sideways. Then the stage is
// larger and in the left half, with the parts under it, and the wish and everybody who can play have the right half
fn beside() { let b = spare()[0]; if b < 0.75 { 0.0 } else { min(b, 1.2) } }
// How many times as large the stage is, and the half with the band
// (Both are worked out in one go, since they're asked for with everything that's drawn: [left, times as large, top], and how much taller)
fn stage_at() { let b = spare()[0]; if b < 0.75 { return [0.0, 1.0, 0.0]; } b = min(b, 1.2); let k = min((b * 2.0 + 0.98) * 0.51, 1.65); [0.01 - b, k, 1.59 - 1.05 * k] }
fn side_at() { let b = spare()[0]; if b < 0.75 { return [0.0, 1.0, 0.0, 1.0]; } b = min(b, 1.2); let all = b * 2.0 + 0.98; let k = min(all - min(all * 0.51, 1.65), 1.5); let tall = (1.57 - k * 0.255) / 0.535; [0.99 + b - k, k, 1.57 - 1.58 * tall, tall] }
fn stage_size() { stage_at()[1] }
fn side_size() { side_at()[1] }
// Where a place on the stage is on the view, and one in the half with the band (which is taller too, under the wish)
fn stage_x(x) { let a = stage_at(); a[0] + x * a[1] }
fn stage_y(y) { let a = stage_at(); a[2] + y * a[1] }
fn side_x(x) { let a = side_at(); a[0] + x * a[1] }
fn side_tall() { side_at()[3] }
fn side_y(y) { let a = side_at(); a[2] + y * a[3] }
fn side_box(x, y, w, h) { let a = side_at(); [a[0] + x * a[1], a[2] + y * a[3], w * a[1], h * a[3]] }
fn on_stage(id, x, y, w, h, label) { let a = stage_at(); let k = a[1]; #{ id: id, x: a[0] + x * k, y: a[2] + y * k, w: w * k, h: h * k, label: label } }
fn on_side(id, x, y, w, h, label) { let b = side_box(x, y, w, h); #{ id: id, x: b[0], y: b[1], w: b[2], h: b[3], label: label } }
fn card_box(i) { side_box(0.025 + (i % 4) * 0.2375, 1.135 + (i / 4) * 0.228, 0.2375, 0.224) }
fn stage_box(i) { let at = stand_at(i); let x = 0.5 + at[0] / 6.0; let v = down_view(at[1], at[2]); let k = stage_size(); [stage_x(x - 0.115), stage_y(v - 0.2), 0.23 * k, 0.215 * k] }
fn part_box(i) { let a = stage_at(); let k = a[1]; [a[0] + (0.225 + i * 0.105) * k, a[2] + 0.957 * k, 0.1 * k, 0.085 * k] }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = []; let band = content("members");
    for i in 0..8 { let b = stage_box(i); let who = this.parts[this.part][i]; all.push(#{ id: "on" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: if who.id == "" { "An empty place on the stage" } else { member_in(band, who.id).name + ", on the stage" } }); }
    all.push(on_stage("play", 0.02, 0.957, 0.195, 0.085, if this.playing { "Stop" } else { "Play" }));
    for i in 0..4 { let b = part_box(i); all.push(#{ id: "part" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: "Part " + (i + 1) }); }
    all.push(on_stage("whole", 0.655, 0.957, 0.325, 0.085, "Whole song"));
    if this.picked >= 0 {
        for i in 0..3 { all.push(on_side("riff" + i, 0.38, 1.075 + i * 0.125, 0.59, 0.115, "Loop " + (i + 1))); }
        all.push(on_side("off", 0.03, 1.475, 0.45, 0.095, "Take off the stage"));
        all.push(on_side("done", 0.52, 1.475, 0.45, 0.095, "Done"));
        return all;
    }
    for i in 0..5 { all.push(on_side("tab" + i, 0.02 + i * 0.192, 1.056, 0.19, 0.07, tabs()[i])); }
    if this.tab < 3 { let who = page_of(this.tab); for i in 0..who.len() { let b = card_box(i); all.push(#{ id: "add " + who[i].id, x: b[0], y: b[1], w: b[2], h: b[3], label: if who[i].id in this.have { who[i].name + ", " + low_words(who[i].says) } else { "Not in the band yet" } }); } }
    if this.tab == 3 {
        let m = content("moods"); for i in 0..m.len() { let b = mood_box(i); all.push(#{ id: "mood " + m[i].id, x: b[0], y: b[1], w: b[2], h: b[3], label: if m[i].id in this.moods { m[i].name } else { "A mood to learn" } }); }
        for i in 0..3 { all.push(on_side("pace" + i, 0.03 + i * 0.317, 1.49, 0.305, 0.085, ["Slower", "Just right", "Faster"][i])); }
    }
    if this.tab == 4 {
        let list = this.song_page(); for i in 0..list.len() { let b = song_box(i); all.push(#{ id: "song" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: list[i][0] }); }
        all.push(on_side("keep", 0.03, 1.49, 0.46, 0.085, if this.is_kept() { "Take off the shelf" } else { "Keep this song" }));
        all.push(on_side("copy", 0.505, 1.49, 0.27, 0.085, "Copy the part before"));
        all.push(on_side("more", 0.79, 1.49, 0.18, 0.085, "More songs"));
    }
    all
}
fn low_words(words) { words.sub_string(0, 1).to_lower() + words.sub_string(1) }
fn mood_box(i) { side_box(0.025 + (i % 4) * 0.2375, 1.135 + (i / 4) * 0.175, 0.2375, 0.17) }
fn song_box(i) { side_box(0.03 + (i % 2) * 0.475, 1.135 + (i / 2) * 0.117, 0.465, 0.112) }
// Six kept songs, each [name, code], the one that was on before a song was opened first
fn song_page() {
    let all = [];
    if this.before != "" { all.push(["What you had before", this.before]); }
    for c in this.songs { all.push([song_name(c), c]); }
    all.extract(this.page * 6, 6)
}
fn is_kept() { this.code() in this.songs }
fn lit(id) {
    if id.starts_with("tab") { return id == "tab" + this.tab; }
    if id.starts_with("part") { return id == "part" + this.part; }
    if id.starts_with("riff") { return this.picked >= 0 && id == "riff" + this.parts[this.part][this.picked].riff; }
    if id.starts_with("pace") { return id == "pace" + this.pace; }
    if id == "whole" { return this.whole; }
    id == "mood " + this.mood
}

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let n = if id.len() > 2 { id.sub_string(id.len() - 1) } else { "0" };
    if id.starts_with("add ") { this.add(id.sub_string(4)); return "keep"; }
    if id.starts_with("mood ") { this.set_mood(id.sub_string(5)); return "keep"; }
    if id.starts_with("song") { let s = this.song_page()[parse_int(n)]; if s[1] == this.before { this.before = ""; } this.visit = false; this.put_on(read_code(s[1])); sound("tap"); return "keep"; }
    if id.starts_with("on") { let i = parse_int(n); this.picked = if this.picked == i || this.parts[this.part][i].id == "" { -1 } else { i }; sound("tap"); return "keep"; }
    if id.starts_with("part") { this.to_part(parse_int(n)); return "keep"; }
    if id.starts_with("riff") { this.parts[this.part][this.picked].riff = parse_int(n); this.touched(); return "keep"; }
    if id.starts_with("tab") { this.tab = parse_int(n); this.page = 0; sound("tap"); return "keep"; }
    if id.starts_with("pace") { this.new_pace(this.mood, parse_int(n)); sound("tap"); return "keep"; }
    switch id {
        "play" => { this.playing = !this.playing; if this.playing { this.from_top(0); } sound(if this.playing { "tap" } else { "off" }); }
        "whole" => { this.whole = !this.whole; this.playing = true; if this.whole { this.picked = -1; if this.filled(this.part) == 0 { this.part = this.next_part(this.part); } } this.from_top(0); sound("tap"); }
        "off" => { this.parts[this.part][this.picked] = #{ id: "", riff: 0 }; this.picked = -1; this.touched(); sound("off"); }
        "done" => { this.picked = -1; sound("tap"); }
        "keep" => this.keep_song(),
        "copy" => this.copy_part(),
        "more" => { let n = this.songs.len() + if this.before != "" { 1 } else { 0 }; this.page = if (this.page + 1) * 6 < n { this.page + 1 } else { 0 }; sound("tap"); }
        _ => return false
    }
    "keep"
}
fn add(id) {
    if !(id in this.have) { sound("no"); this.say_so("They'll join when a wish is met."); return; }
    let here = this.parts[this.part];
    let free = -1;
    for i in 0..8 { if here[i].id == id { this.picked = i; sound("tap"); return; } }
    // The front fills first
    for i in 0..8 { if here[i].id == "" { free = i; break; } }
    if free < 0 { sound("no"); this.say_so("The stage is full. Tap somebody on it to send them off."); return; }
    this.parts[this.part][free] = #{ id: id, riff: 0 };
    this.touched();
    if !this.playing { this.playing = true; this.from_top(0); }
    sound("tap");
}
fn to_part(p) {
    if p > 3 { p = 0; } if p < 0 { p = 3; }
    this.part = p; this.picked = -1; this.whole = false; this.ahead = []; this.changed = max(this.beat, 0); sound("tap");
}
// A new mood or speed from the next sixteenth on, without missing a beat
fn new_pace(mood, pace) {
    let at = this.zero + this.next * this.step_time();
    this.mood = mood; this.pace = pace;
    this.zero = at - this.next * this.step_time();
    this.changed = max(this.next - 1, 0);
}
fn set_mood(id) {
    if !(id in this.moods) { sound("no"); this.say_so("You'll learn it when a wish is met."); return; }
    this.new_pace(id, this.pace); sound("tap");
}
fn keep_song() {
    let c = this.code();
    if c == "" { sound("no"); this.say_so("Put somebody on the stage first."); return; }
    if this.is_kept() { this.songs = this.songs.filter(|s| s != c); this.say_so("Off the shelf. It's still on the stage."); sound("off"); return; }
    if this.songs.len() >= 60 { sound("no"); this.say_so("The shelf is full. Open one and take it off."); return; }
    this.songs.insert(0, c); this.page = 0;
    this.say_so("Kept: " + song_name(c)); sound("yes");
}
fn copy_part() {
    let from = if this.part == 0 { 0 } else { this.part - 1 };
    if this.part == 0 || this.filled(from) == 0 { sound("no"); this.say_so("Go to an empty part, and the one before it is copied."); return; }
    if this.filled(this.part) > 0 { sound("no"); this.say_so("There's already somebody in this part."); return; }
    this.parts[this.part] = this.parts[from]; this.touched(); sound("yes");
    this.say_so("Part " + this.part + " copied. Now change something!");
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    switch key {
        " " => { this.on_spot("play"); true }
        "w" => { this.on_spot("whole"); true }
        "q" => { this.to_part(this.part - 1); true }
        "e" => { this.to_part(this.part + 1); true }
        "1" | "2" | "3" | "4" => { this.to_part(parse_int(key) - 1); true }
        "Backspace" => { if this.picked < 0 { return false; } this.on_spot("done"); true }
        _ => false
    }
}
fn finished() { false }
fn status() { if this.wish != () && this.party > 0.0 { "Wish met!" } else { mood_named(this.mood).name + ", part " + (this.part + 1) } }

/* ---- The stage, seen from above at 28 degrees, 6 wide ---- */

fn down_view(y, z) { 0.8 + (z * 0.469 - y * 0.883) / 6.0 }
fn stand_at(i) { if i < 4 { [[-0.76, 0.76, -2.25, 2.25][i], 0.0, 0.2] } else { [[-0.7, 0.7, -2.05, 2.05][i - 4], 0.72, -2.0] } }

fn build_prop(prop) {
    let gold = "#ffc83d";
    switch prop {
        "drum" => { solid_can(#{ x: 0, y: 0.36, z: 0, w: 0.72, h: 0.34, tilt: 90, color: "#e0483c" }); solid_can(#{ x: 0, y: 0.36, z: 0.18, w: 0.66, h: 0.04, tilt: 90, color: "#fff6ea" }); solid_can(#{ x: 0, y: 0.36, z: 0.16, w: 0.76, h: 0.05, tilt: 90, color: gold }); }
        "snare" => { solid_can(#{ x: 0, y: 0.32, z: 0, w: 0.56, h: 0.24, color: "#4fa8e0" }); solid_can(#{ x: 0, y: 0.45, z: 0, w: 0.52, h: 0.03, color: "#fff6ea" }); for i in 0..3 { put_rod(sin(i * 2.1) * 0.18, 0.1, cos(i * 2.1) * 0.18, 0.05, 0.22, "#c8d0dc", 0, 0); } for s in [-1, 1] { put_rod(s * 0.1, 0.54, 0.1, 0.05, 0.42, "#ffe2b0", 60, s * 30); } }
        "cymbal" => { put_rod(0, 0.25, 0, 0.05, 0.5, "#c8d0dc", 0, 0); solid_can(#{ x: 0, y: 0.5, z: 0, w: 0.66, h: 0.05, top: 0.8, round: 0.02, tilt: 14, color: gold }); solid_can(#{ x: 0, y: 0.58, z: 0, w: 0.66, h: 0.05, top: 0.6, round: 0.02, tilt: 14, color: gold }); }
        "shaker" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.2, y: 0.42, z: 0, w: 0.26, h: 0.34, d: 0.26, roll: s * 20, color: ["#ff8a3d", "#4fc87a"][(s + 1) / 2] }); put_rod(s * 0.13, 0.18, 0, 0.07, 0.28, "#ffe2b0", 0, s * 20); } }
        "block" => { solid_can(#{ x: 0, y: 0.24, z: 0, w: 0.36, h: 0.72, roll: 90, round: 0.05, color: "#a8623c" }); put_box(0, 0.38, 0.1, 0.44, 0.07, 0.06, "#5a3020"); put_ball(0.24, 0.52, 0.12, 0.15, "#ffe2b0"); put_rod(0.34, 0.6, 0.12, 0.05, 0.34, "#ffe2b0", 0, 60); }
        "bass" => { solid_ball(#{ x: 0, y: 0.3, z: 0, w: 0.5, h: 0.52, d: 0.2, color: "#a84a2c" }); solid_ball(#{ x: 0, y: 0.52, z: 0, w: 0.36, h: 0.36, d: 0.18, color: "#a84a2c" }); put_box(0, 0.85, 0.05, 0.09, 0.62, 0.07, "#3a2028"); put_ball(0, 1.18, 0.05, 0.14, gold); put_box(0, 0.36, 0.11, 0.13, 0.05, 0.05, "#fff6ea"); }
        "tuba" => { for i in 0..8 { let a = i * 0.785; put_ball(sin(a) * 0.19, 0.28 + cos(a) * 0.19, 0, 0.2, gold); } solid_can(#{ x: 0.2, y: 0.66, z: 0, w: 0.2, h: 0.5, top: 2.6, color: gold }); solid_can(#{ x: 0.2, y: 0.9, z: 0, w: 0.44, h: 0.03, color: "#a86a10" }); }
        "keys" => { put_box(0, 0.36, 0, 0.92, 0.14, 0.36, "#7a4ac8", 0.03); put_box(0, 0.44, 0.05, 0.84, 0.03, 0.22, "#ffffff"); for i in 0..7 { if i != 2 { put_box(-0.35 + i * 0.115, 0.465, 0.01, 0.055, 0.03, 0.13, "#2a2230"); } } for s in [-1, 1] { put_rod(s * 0.3, 0.15, 0, 0.05, 0.36, "#c8d0dc", 0, s * 24); } }
        "guitar" => { solid_ball(#{ x: -0.12, y: 0.32, z: 0, w: 0.48, h: 0.42, d: 0.16, color: "#ff9a3d" }); solid_ball(#{ x: 0.1, y: 0.42, z: 0, w: 0.34, h: 0.32, d: 0.15, color: "#ff9a3d" }); solid_ball(#{ x: -0.03, y: 0.37, z: 0.06, w: 0.16, h: 0.16, d: 0.06, color: "#4a2418" }); put_rod(0.4, 0.55, 0.03, 0.08, 0.56, "#6a3420", 0, 62); put_box(0.68, 0.7, 0.03, 0.16, 0.12, 0.06, "#6a3420"); }
        "squeeze" => { for i in 0..5 { solid_block(#{ x: -0.2 + i * 0.1, y: 0.34, z: 0, w: 0.09, h: 0.42 - (i % 2) * 0.07, d: 0.26, color: ["#ffffff", "#e0486a"][i % 2] }); } for s in [-1, 1] { put_box(s * 0.32, 0.34, 0, 0.13, 0.48, 0.3, "#4a3ac8", 0.04); for k in 0..3 { put_ball(s * 0.32, 0.22 + k * 0.12, 0.16, 0.07, "#ffffff"); } } }
        "horn" => { put_rod(0, 0.42, 0.2, 0.09, 0.6, gold, 80, 0); solid_can(#{ x: 0, y: 0.38, z: 0.52, w: 0.12, h: 0.26, top: 3.0, tilt: 80, color: gold }); for i in 0..3 { put_rod(0, 0.52, 0.08 + i * 0.1, 0.06, 0.14, "#fff6ea", 0, 0); } }
        "flute" => { put_rod(0.18, 0.44, 0.12, 0.09, 0.8, "#dfe8f4", 0, 74); for i in 0..5 { put_ball(0.02 + i * 0.1, 0.45 + i * 0.028, 0.17, 0.05, gold); } }
        "fiddle" => { solid_ball(#{ x: 0.05, y: 0.42, z: 0.05, w: 0.3, h: 0.32, d: 0.12, color: "#c8502c" }); solid_ball(#{ x: 0.2, y: 0.47, z: 0.05, w: 0.22, h: 0.24, d: 0.11, color: "#c8502c" }); put_rod(0.42, 0.54, 0.07, 0.05, 0.36, "#3a2028", 0, 72); put_rod(0.12, 0.5, 0.16, 0.03, 0.74, "#fff0d0", 0, -34); }
        "bells" => { put_rod(0, 0.72, 0, 0.05, 0.9, "#7a4ac8", 0, 90); for s in [-1, 1] { put_rod(s * 0.44, 0.36, 0, 0.06, 0.74, "#7a4ac8", 0, 0); } for i in 0..4 { let x = -0.3 + i * 0.2; let s = 0.24 - i * 0.03; solid_can(#{ x: x, y: 0.56, z: 0, w: s, h: s, top: 0.45, round: 0.03, color: [gold, "#ff86b8", "#7fd8f0", "#8fe07a"][i] }); put_ball(x, 0.56 - s * 0.55, 0, 0.07, "#fff6ea"); } }
        "harp" => { put_rod(-0.24, 0.5, 0, 0.1, 0.96, gold, 0, 8); put_rod(0.06, 0.92, 0, 0.09, 0.6, gold, 0, 70); put_rod(0.08, 0.38, 0, 0.12, 0.96, gold, 0, 44); for i in 0..4 { let x = -0.12 + i * 0.1; put_box(x, 0.56 + i * 0.07, 0, 0.018, 0.68 - i * 0.12, 0.018, "#ffffff"); } }
        "chimes" => { put_rod(0, 0.92, 0, 0.05, 0.9, "#c8d0dc", 0, 90); for i in 0..5 { let x = -0.34 + i * 0.17; put_box(x, 0.82, 0, 0.015, 0.18, 0.015, "#ffffff"); solid_star(#{ x: x, y: 0.62 - (i % 2) * 0.12, z: 0, size: 0.2, d: 0.07, color: ["#ffe27a", "#8fdcff", "#ff9ac8"][i % 3], look: "glow" }); } put_rod(0.44, 0.46, 0, 0.05, 0.92, "#c8d0dc", 0, 0); }
        _ => { put_rod(0, 0.28, 0, 0.05, 0.56, "#c8d0dc", 0, 0); solid_can(#{ x: 0, y: 0.03, z: 0, w: 0.36, h: 0.05, color: "#4a4058" }); solid_ball(#{ x: 0, y: 0.62, z: 0, size: 0.22, color: "#4a4058" }); put_can(0, 0.55, 0, 0.18, 0.05, gold); }
    }
}

fn draw_stage() {
    // (Held sideways, it looks at a place beside and over the stage, so the stage is where stage_x and stage_y say)
    let z = stage_size(); let aside = if z == 1.0 { 0.0 } else { ((0.5 - stage_x(0.0)) / z - 0.5) * 6.0 }; let up = if z == 1.0 { 0.0 } else { (0.79 / z - 0.25) * 6.0 };
    camera_flat(aside, 9.39 + up * 0.883, 17.656 - up * 0.469, aside, up * 0.883, up * -0.469, 6.0 / z);
    sunlight(-0.35, 0.9, 0.8, 0.86);
    let mood = mood_named(this.mood);
    if model("stage " + this.mood) {
        put_box(0, 4, -4.6, 34, 14, 0.3, mix(mood.dark, "#1a1440", 0.25));
        // The mood's sign on the back wall, large and faint, with smaller ones around it
        for i in 0..22 { solid_ball(#{ x: -3.0 + luck(i) * 6.0, y: 0.5 + luck(i + 40) * 1.4, z: -4.42, w: 0.09 + luck(i + 80) * 0.1, h: 0.09 + luck(i + 80) * 0.1, d: 0.04, color: mix(mood.color, "#ffffff", 0.4), look: "glow" }); }
        put_box(0, -0.25, -1.2, 34, 0.5, 4.3, "floor"); for i in -8..9 { put_box(i * 0.62, 0.001, -1.2, 0.03, 0.01, 4.3, "floor2"); }
        // The back row stands higher
        put_box(0, 0.35, -2.7, 5.4, 0.72, 2.2, mix(mood.color, "#40204a", 0.4), 0.05); put_box(0, 0.7, -1.62, 5.4, 0.06, 0.05, "gold");
        put_box(0, -1.2, 1.0, 34, 2.4, 0.12, mix(mood.dark, "#1a1440", 0.2)); put_box(0, 0.0, 1.0, 34, 0.12, 0.2, "gold");
        // Curtains
        for s in [-1, 1] { for i in 0..4 { solid_can(#{ x: s * (3.2 - i * 0.17), y: 2.2, z: -3.6 + (i % 2) * 0.12, w: 0.27, h: 7, color: if i % 2 == 0 { "curtain" } else { mix("curtain", "#400820", 0.3) } }); } }
        for i in 0..13 { solid_ball(#{ x: (i - 6) * 0.52, y: 5.0, z: -3.3, w: 0.6, h: 0.62, d: 0.3, color: if i % 2 == 0 { "curtain" } else { mix("curtain", "#400820", 0.25) } }); }
        end_model();
    }
    solid_model("stage " + this.mood, #{});
    let len = this.step_time();
    let beat = if this.playing && this.beat >= 0 { this.beat / 4 } else { -1 };
    let since = if beat >= 0 { max(this.time - (this.zero + beat * 4 * len), 0.0) } else { 9.0 };
    let pulse = max(1.0 - since * 3.0, 0.0);
    solid_shape_mark(mood, pulse);
    // Lamps along the front, one for each beat of two bars
    for i in 0..8 { let on = beat >= 0 && beat % 8 == i; solid_ball(#{ x: -2.45 + i * 0.7, y: 0.12, z: 1.02, size: if on { 0.2 + pulse * 0.08 } else { 0.15 }, color: if on { "#fff2a0" } else { mix(mood.color, "#201838", 0.5) }, look: if on { "glow" } else { "plain" } }); }
    this.draw_band(len);
    this.draw_crowd(beat, since, len);
}
fn solid_shape_mark(mood, pulse) { solid_sign(mood.mark, 0, 1.0, -4.3, 0.95 + pulse * 0.14, mood.color); }
// The mood's own sign, made of round things so it shines
fn solid_sign(mark, x, y, z, size, color) {
    if model("mark " + mark) {
        let c = "#ffffff";
        switch mark {
            "sun" => { put_ball(0, 0, 0, 0.6, "#ffe27a"); for i in 0..8 { let a = i * 0.785; put_ball(sin(a) * 0.48, cos(a) * 0.48, 0, 0.15, "#ffc83d"); } }
            "cloud" => { for b in [[-0.3, -0.05, 0.42], [0, 0.1, 0.56], [0.32, -0.04, 0.44], [0, -0.1, 0.4]] { solid_ball(#{ x: b[0], y: b[1], z: 0, w: b[2], h: b[2] * 0.9, d: 0.3, color: c }); } }
            "club" => { for b in [[-0.2, 0, 0.36], [0.2, 0, 0.36], [0, 0.28, 0.36]] { put_ball(b[0], b[1], 0, b[2], "#8ff0b8"); } put_box(0, -0.24, 0, 0.12, 0.4, 0.1, "#8ff0b8"); }
            "shield" => { solid_star(#{ x: 0, y: 0, z: 0, size: 1.0, d: 0.2, color: "#ffd23d" }); }
            "drop" => { for i in 0..5 { let x = -0.4 + i * 0.2; solid_ball(#{ x: x, y: 0.2 - (i % 2) * 0.35, z: 0, w: 0.14, h: 0.32, d: 0.12, roll: 12, color: "#bfe8ff" }); } }
            "heart" => { for s in [-1, 1] { solid_ball(#{ x: s * 0.17, y: 0.1, z: 0, w: 0.4, h: 0.62, d: 0.25, roll: s * 40 * -1, color: "#ff5f8f" }); } }
            "moon" => { for i in 0..9 { let a = 0.5 + i * 0.27; put_ball(cos(a + 0.6) * 0.4, sin(a + 0.6) * 0.4, 0, 0.1 + sin(i * 0.3927) * 0.16, "#fff2b0"); } }
            _ => { put_box(0, -0.2, 0, 0.8, 0.2, 0.16, "#ffc83d", 0.04); for i in 0..3 { solid_can(#{ x: (i - 1) * 0.3, y: 0.08, z: 0, w: 0.28, h: 0.42, top: 0, color: "#ffc83d" }); put_ball((i - 1) * 0.3, 0.32, 0, 0.13, "#ff6f9a"); } }
        }
        end_model();
    }
    solid_model("mark " + mark, #{ x: x, y: y, z: z, size: size });
}

fn draw_band(len) {
    let here = this.parts[this.part]; let band = content("members");
    for i in 0..8 {
        let at = stand_at(i);
        let who = here[i];
        if who.id == "" {
            solid_can(#{ x: at[0], y: at[1] + 0.015, z: at[2], w: 0.8, h: 0.03, round: 0.01, color: fade("#ffffff", 0.22) });
            continue;
        }
        let m = member_in(band, who.id);
        // A ring of light on the floor, brighter for whoever is picked
        solid_can(#{ x: at[0], y: at[1] + 0.02, z: at[2], w: if i == this.picked { 1.36 } else { 1.12 }, h: 0.04, round: 0.01, color: if i == this.picked { "#fff2a0" } else { fade(m.color, 0.5) }, look: if i == this.picked { "glow" } else { "plain" } });
        let since = this.time - this.hits[i];
        let hop = if this.playing && since < 0.3 { sin(since / 0.3 * 3.1416) } else { 0.0 };
        let sing = m.prop == "mic" || m.prop == "horn" || m.prop == "flute";
        let how = #{ name: "band " + m.id, x: at[0], y: at[1] + 0.04 + hop * 0.13, z: at[2], size: 0.98, color: m.color, wears: m.wears, loose: 0.8, mood: if !this.playing { "happy" } else if hop > 0.05 { "joy" } else { "happy" }, turn: if i % 2 == 0 { 8 } else { -8 } };
        if m.id == "gloom" { how.eyes = "slits"; }
        solid_goo(how);
        if model("prop " + m.prop) { build_prop(m.prop); end_model(); }
        solid_model("prop " + m.prop, #{ x: at[0] + 0.05, y: at[1] + 0.03 + hop * (if sing { 0.13 } else { 0.04 }), z: at[2] + 0.55, size: 0.78, roll: hop * (if i % 2 == 0 { 7 } else { -7 }) });
    }
}
// The crowd grows with each wish that's met, and hops along
fn draw_crowd(beat, since, len) {
    let n = min(4 + this.met / 2, 13);
    let glad = this.party > 0.0;
    let any = this.filled(this.part) > 0;
    for i in 0..n {
        let x = -2.7 + (i * 5 % 13) * 0.45;
        let phase = if (beat + i) % 2 == 0 { 1.0 } else { 0.35 };
        let hop = if beat >= 0 && any { abs(sin(min(since / (len * 4.0), 1.0) * 3.1416)) * phase * (if glad { 0.34 } else { 0.15 }) } else { 0.0 };
        let c = ["#5fb8ff", "#ffd23d", "#ff8ab4", "#7fd84a", "#c89aff", "#ff9a5a", "#6fe0c8"][i % 7];
        solid_goo(#{ name: "fan" + i, x: x, y: -0.62 + (i % 3) * 0.05 + hop, z: 1.55 + (i % 2) * 0.2, size: 0.52, color: c, turn: 180 + (i * 37 % 40) - 20, wears: [["bunny_ears"], [], ["party_hat"], ["cat_ears"], [], ["antennae"], ["beanie"]][i % 7], loose: 0.6 });
    }
}

/* ---- Words and buttons ---- */

// The same as without "side_", at a place in the half with the band. The wish keeps its shape, at the top
fn side_rect(x, y, w, h, round, color) { let a = side_at(); let k = a[1]; rect(a[0] + x * k, a[2] + y * a[3], w * k, h * a[3], round * k, color); }
fn side_text(words, x, y, size, color) { let a = side_at(); text(words, a[0] + x * a[1], a[2] + y * a[3], size * a[1], color); }
fn side_button(x, y, w, h, words, color, can) {
    let b = side_box(x, y, w, h); let k = side_size();
    if k == 1.0 { draw_button(#{ x: x, y: y, w: w, h: h }, words, color, can); return; }
    rect(b[0], b[1], b[2], b[3], 0.055 * k, if can { color } else { "off" }); text(words, b[0] + b[2] / 2.0, b[1] + b[3] / 2.0 + 0.002, fits(words, b[2] - 0.07, 0.046 * k), if can && color == "button" { paint("button_ink") } else { "light" });
}
fn wish_rect(x, y, w, h, round, color) { let a = side_at(); let k = a[1]; rect(a[0] + x * k, y * k, w * k, h * k, round * k, color); }
fn wish_sign(kind, x, y, w, h, color) { let a = side_at(); let k = a[1]; sign(kind, a[0] + x * k, y * k, w * k, h * k, color); }
fn wish_text(words, x, y, size, color) { let a = side_at(); let k = a[1]; text(words, a[0] + x * k, y * k, size * k, color); }
// A few words over the stage
fn stage_words(words, y, part) { let k = stage_size(); let s = fits(words, 0.8, 0.042); let w = min(words.len() * s * 0.56 + 0.08, 0.94) * k; rect(stage_x(0.5) - w / 2.0, y - 0.038 * k, w, 0.076 * k, 0.038 * k, fade("ink", 0.86 * part)); text(words, stage_x(0.5), y + 0.002, s * k, fade("light", part)); }

fn draw_wish() {
    let w = this.wish; let k = side_size();
    wish_rect(0.02, 0.018, 0.96, 0.232, 0.045, "shade"); wish_rect(0.025, 0.018, 0.95, 0.222, 0.042, "panel");
    let met = this.party > 0.0;
    goo_wearing(#{ name: "wisher" + this.met, x: side_x(0.045), y: 0.06 * k, size: 0.15 * k, color: w.color, mood: if met { "joy" } else { "happy" }, eyes: if w.who == "The King of Gloom" { "slits" } else { "round" } }, w.wears);
    text_left(w.who, side_x(0.225), 0.05 * k, 0.034 * k, "off");
    let says = if met { this.card } else { w.says };
    text_box(says, side_x(0.22), 0.068 * k, 0.74 * k, 0.088 * k, 0.043 * k, "ink");
    if met { wish_sign("heart", 0.56, 0.17, 0.05, 0.05, "button"); wish_sign("heart", 0.64, 0.165, 0.06, 0.06, "button"); wish_sign("heart", 0.73, 0.17, 0.05, 0.05, "button"); return; }
    let n = w.needs.len();
    let wide = min(0.75 / n, 0.25);
    for i in 0..n {
        let ok = this.is_need(w.needs[i]) && (this.filled(this.part) > 0 || w.needs[i][0] == "mood");
        let x = 0.218 + i * wide;
        wish_rect(x, 0.168, wide - 0.012, 0.056, 0.026, if ok { "good" } else { "off" });
        let tick = n <= 4 && ok;
        if tick { wish_sign("check", x + 0.012, 0.183, 0.028, 0.028, "light"); }
        let words = need_words(w.needs[i]);
        wish_text(words, x + (wide - 0.012) / 2.0 + if tick { 0.014 } else { 0.0 }, 0.197, min(0.034, (wide - (if tick { 0.062 } else { 0.024 })) * 1.7 / words.len()), "light");
        if n > 4 && ok { let e = x + wide - 0.036; wish_rect(e, 0.15, 0.036, 0.036, 0.018, "good"); wish_rect(e + 0.004, 0.154, 0.028, 0.028, 0.014, "panel"); wish_sign("check", e + 0.007, 0.157, 0.022, 0.022, "good"); }
    }
}
fn row_button(x, w, words, color) {
    let k = stage_size(); let b = #{ x: stage_x(x), y: stage_y(0.957), w: w * k, h: 0.085 * k };
    if k == 1.0 { draw_button(b, words, color, true); return; }
    rect(b.x, b.y, b.w, b.h, 0.036 * k, color); text(words, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(words, b.w - 0.05 * k, 0.0391 * k), if color == "button" { paint("button_ink") } else { "light" });
}
fn draw_row() {
    let k = stage_size();
    row_button(0.02, 0.195, if this.playing { "Stop" } else { "Play" }, "button");
    for i in 0..4 {
        let b = part_box(i); let on = i == this.part; let n = this.filled(i);
        rect(b[0], b[1] + 0.005 * k, b[2], b[3], 0.03 * k, "shade");
        rect(b[0], b[1], b[2], b[3], 0.03 * k, if on { "gold" } else { "panel" });
        text("" + (i + 1), b[0] + 0.05 * k, b[1] + 0.034 * k, 0.05 * k, "ink");
        // How many play in it
        for j in 0..n { plain_oval(b[0] + (0.05 - min(n, 4) * 0.0085 + (j % 4) * 0.017) * k, b[1] + (0.059 + (j / 4) * 0.012) * k, 0.011 * k, 0.011 * k, "button"); }
    }
    row_button(0.655, 0.325, "Whole song", if this.whole { "good" } else { "off" });
}
fn draw_card_face(m, b, on) {
    let have = m.id in this.have; let s = side_size();
    rect(b[0] + 0.006, b[1] + 0.008, b[2] - 0.012, b[3] - 0.012, 0.03 * s, "shade");
    rect(b[0] + 0.006, b[1] + 0.003, b[2] - 0.012, b[3] - 0.012, 0.03 * s, if on { "gold" } else { "panel" });
    // (What's on a card is in the middle of it, however tall it is)
    let mid = b[0] + b[2] / 2.0; let top = b[1] + (b[3] - 0.224 * s) / 2.0;
    if !have { sign("star", mid - 0.045 * s, top + 0.055 * s, 0.09 * s, 0.09 * s, fade("off", 0.35)); text("A wish away", mid, top + 0.188 * s, 0.028 * s, "off"); return; }
    goo_wearing(#{ name: "card " + m.id, x: mid - 0.062 * s, y: top + 0.026 * s, size: 0.112 * s, color: m.color, mood: if on { "joy" } else { "happy" }, eyes: if m.id == "gloom" { "slits" } else { "round" } }, m.wears);
    text(m.name, mid, top + 0.155 * s, min(0.035, 0.36 / m.name.len()) * s, "ink");
    text(m.says, mid, top + 0.185 * s, min(0.0255, 0.36 / m.says.len()) * s, if on { "ink" } else { mix("off", "ink", 0.45) });
    for k in content("kinds") { if k[0] == m.kind { sign(k[2], b[0] + 0.016 * s, b[1] + 0.013 * s, 0.036 * s, 0.036 * s, k[3]); } }
}
fn draw_panel() {
    let k = side_size();
    if beside() == 0.0 { rect(0.0, 1.045, 1.0, 0.7, 0.0, "shade"); } else { rect(stage_x(1.0) + 0.01, -0.1, 3.0, 1.9, 0.0, mix(mood_named(this.mood).dark, "#1a1440", 0.72)); }
    if this.picked >= 0 { this.draw_picked(); return; }
    for i in 0..5 { let on = i == this.tab; let x = 0.02 + i * 0.192; side_rect(x, 1.058, 0.186, 0.064, 0.03, if on { "gold" } else { fade("light", 0.16) }); side_text(tabs()[i], x + 0.093, 1.091, 0.036, if on { "ink" } else { "light" }); }
    if this.tab < 3 {
        let who = page_of(this.tab);
        for i in 0..who.len() { let on = false; for w in this.parts[this.part] { if w.id == who[i].id { on = true; } } this.draw_card_face(who[i], card_box(i), on); }
    }
    if this.tab == 3 {
        let all = content("moods");
        for i in 0..all.len() {
            let m = all[i]; let b = mood_box(i); let have = m.id in this.moods; let on = m.id == this.mood;
            rect(b[0] + 0.006, b[1] + 0.008, b[2] - 0.012, b[3] - 0.012, 0.03, "shade"); rect(b[0] + 0.006, b[1] + 0.003, b[2] - 0.012, b[3] - 0.012, 0.03, if on { "gold" } else if have { m.color } else { "off" });
            let mid = b[0] + b[2] / 2.0; let top = b[1] + (b[3] - 0.17 * k) / 2.0;
            if have { sign(m.mark, mid - 0.04 * k, top + 0.022 * k, 0.08 * k, 0.08 * k, if on { m.dark } else { "light" }); text(m.name, mid, top + 0.13 * k, 0.036 * k, if on { "ink" } else { "light" }); }
            else { sign("star", mid - 0.035 * k, top + 0.028 * k, 0.07 * k, 0.07 * k, fade("light", 0.4)); text("A wish away", mid, top + 0.13 * k, 0.028 * k, "light"); }
        }
        for i in 0..3 { side_button(0.03 + i * 0.317, 1.49, 0.305, 0.085, ["Slower", "Just right", "Faster"][i], if i == this.pace { "good" } else { "off" }, true); }
    }
    if this.tab == 4 {
        let list = this.song_page(); let c = this.code(); let band = content("members");
        for i in 0..6 {
            let b = song_box(i);
            if i >= list.len() { rect(b[0], b[1], b[2], b[3] - 0.008, 0.03, fade("light", 0.08)); continue; }
            let on = list[i][1] == c;
            rect(b[0], b[1] + 0.005, b[2], b[3] - 0.01, 0.03, "shade"); rect(b[0], b[1], b[2], b[3] - 0.01, 0.03, if on { "gold" } else { "panel" });
            // A few of its colors, which every song has its own mix of
            let song = read_code(list[i][1]); let n = 0; let top = b[1] + (b[3] - 0.112 * k) / 2.0;
            for p in song.parts { for w in p { if w.id != "" && n < 14 { plain_oval(b[0] + (0.03 + n * 0.029) * k, top + 0.07 * k, 0.022 * k, 0.022 * k, member_in(band, w.id).color); n += 1; } } }
            text_left(list[i][0], b[0] + 0.03 * k, top + 0.036 * k, min(0.036, 0.74 / list[i][0].len()) * k, "ink");
        }
        if list.is_empty() { side_text("Songs you keep stand here.", 0.5, 1.31, 0.042, "light"); }
        side_button(0.03, 1.49, 0.46, 0.085, if this.is_kept() { "Take off the shelf" } else { "Keep this song" }, if this.is_kept() { "off" } else { "button" }, c != "");
        side_button(0.505, 1.49, 0.27, 0.085, "Copy part", "off", this.part > 0);
        side_button(0.79, 1.49, 0.18, 0.085, "More", "off", this.songs.len() > 5);
    }
}
// Somebody on the stage, and their three loops drawn as notes
fn draw_picked() {
    let who = this.parts[this.part][this.picked]; let m = member(who.id); let k = side_size(); let face = side_y(1.2575) - 0.1825 * k;
    side_rect(0.03, 1.075, 0.33, 0.365, 0.04, "panel");
    goo_wearing(#{ name: "picked", x: side_x(0.095), y: face + 0.045 * k, size: 0.2 * k, color: m.color, mood: "joy", eyes: if m.id == "gloom" { "slits" } else { "round" } }, m.wears);
    text(m.name, side_x(0.195), face + 0.29 * k, 0.05 * k, "ink"); text(m.says, side_x(0.195), face + 0.333 * k, min(0.034, 0.5 / m.says.len()) * k, "off");
    let now = if this.playing && this.beat >= 0 { this.beat % 32 } else { -1 };
    let a = side_at();
    for i in 0..3 {
        let y = 1.075 + i * 0.125; let on = i == who.riff;
        side_rect(0.38, y + 0.005, 0.59, 0.112, 0.03, "shade"); side_rect(0.38, y, 0.59, 0.112, 0.03, if on { "gold" } else { "panel" });
        let r = m.riffs[i];
        for j in 0..32 {
            let x = a[0] + (0.405 + j * 0.017) * k;
            let l = r[j].to_string();
            if l == "." { if j % 4 == 0 { plain_oval(x + 0.004 * k, a[2] + (y + 0.052) * a[3], 0.006 * k, 0.006 * k, fade("ink", 0.25)); } continue; }
            let up = if l == "x" { 0.5 } else if l == "o" { 0.2 } else { parse_int(l) / 8.0 };
            let size = if l == "o" { 0.011 } else { 0.0165 };
            plain_oval(x, a[2] + (y + 0.082 - up * 0.062) * a[3], size * k, size * 1.25 * k, if on && j == now { "button" } else { "ink" });
        }
    }
    side_button(0.03, 1.475, 0.45, 0.095, "Send off", "off", true);
    side_button(0.52, 1.475, 0.45, 0.095, "Done", "good", true);
}

fn draw() {
    this.draw_stage();
    // (The half with the band has the wish on it, when there is one)
    if beside() == 0.0 { this.draw_wish(); }
    if this.filled(this.part) == 0 && !this.talking() { let words = if this.met > 0 { "Nobody's in part " + (this.part + 1) + " yet" } else if beside() == 0.0 { "Tap somebody below to put them on" } else { "Tap somebody to put them on" }; if beside() == 0.0 { hint(words, 0.6); } else { stage_words(words, stage_y(0.6), 1.0); } }
    this.draw_panel();
    if beside() > 0.0 { this.draw_wish(); }
    this.draw_row();
    if beside() == 0.0 { this.draw_note(0.31); } else if this.note_time > 0.0 { stage_words(this.note, 0.12, min(this.note_time * 4.0, 1.0)); }
    this.draw_talk();
}

/* ---- A demo ---- */
// A few wishes are met, one after another: whoever they need comes on stage, and whoever doesn't fit goes off

fn watch_start() {
    this.told = content("tale").keys(); this.talk = [];
    this.have = content("members").map(|m| m.id); this.moods = content("moods").map(|m| m.id);
    this.met = content("wishes").len() + random(30); this.wish = this.new_wish(); this.acts = 0; this.plan = [];
}
fn next_press() {
    let next = this.from_plan();
    if next != () { return next; }
    if this.party > 0.0 { return (); }
    if this.acts >= 14 && this.is_met() { return ["wait", 0.5]; }
    if this.acts >= 14 { return "next"; }
    if this.picked >= 0 { return ["spot", "done"]; }
    let free = 8 - this.filled(this.part);
    for need in this.wish.needs {
        if this.is_need(need) { continue; }
        this.acts += 1;
        let what = need[0]; let n = need[1];
        if what == "mood" { this.plan = ["tab3", "mood " + n]; }
        else if what == "parts" { let p = 0; while p < 3 && this.filled(p) > 0 { p += 1; } this.plan = ["part" + p, "tab4", "copy"]; }
        else if (what == "all" && this.filled(this.part) > n) || n == 0 || free == 0 {
            // Somebody the wish has no use for makes room
            for i in 0..8 { let who = this.parts[this.part][i].id; if who != "" && (n != 0 || member(who).kind == what) { this.plan = ["on" + i, ["wait", 0.6], "off"]; break; } }
        } else {
            let here = this.parts[this.part].map(|who| who.id);
            for tab in 0..3 { let some = page_of(tab).filter(|m| !here.contains(m.id) && (what == "all" || m.id == n || m.kind == what)); if some.len() > 0 {
                this.plan = ["tab" + tab, "add " + some[random(some.len())].id];
                // Now and then with another of their loops
                if this.acts % 3 == 1 { let i = 0; while i < 7 && this.parts[this.part][i].id != "" { i += 1; } this.plan += ["on" + i, "riff" + (1 + random(2)), "done"]; }
                break;
            } }
        }
        if this.plan.is_empty() { return "next"; }
        return this.from_plan();
    }
    // (It's heard for a bar before anybody is glad)
    ["wait", 0.5]
}
