// Goo Fishing. Every fish is a goo who likes being visited: it takes hold of the float, comes in, has its picture taken, and swims
// off again. `content.fish` has them all, as #{ id, name, waters, seasons, hours, deep, long, pull, rare, ... }, where seasons and
// hours are lists of numbers from 0 (spring, morning) to 3 (winter, night), and deep is 0 near the shore, 1 further out, or 2 far out.
// The water is flat at y 0. You sit at the front, and Z goes down toward the far shore.

fn theme() { #{ button: "hero", button_ink: "light", star: "star", ink: "ink", shade: "shade", panel: "light", closed: "off", path: "light" } }
fn season_name(n) { ["Spring", "Summer", "Autumn", "Winter"][n] }
fn hour_name(n) { ["morning", "day", "evening", "night"][n] }
fn all_fish() { content("fish") }
fn waters() { content("waters") }
fn fish_of(id) { for f in all_fish() { if f.id == id { return f; } } () }
fn home() { [0.75, 4.4] }
fn wide_at(z) { 1.9 + (4.0 - z) * 0.27 }

fn start(puzzle) {
    #{ screen: "map", water: 0, season: 0, hour: 0, time: 0.0, talk: [], told: [], said: 0, book: #{}, visits: 0, page: 0, looking: "", shadows: [], line: (), mark: [0.0, -1.0], aiming: false, keys: false,
        photo: (), note: "", note_time: 0.0, wish: (), wishes: 0, float: 0, hat: 0, sky: [0.0, 0.0], dusk: 1.0, last_hour: 0, tired: false, casts: 0, slips: 0, known: 0, splashes: [] }
}

fn met() { this.book.keys().len() }
fn stars_of(id) { let b = this.book[id]; if b == () { 0 } else { 1 + (if b.big { 1 } else { 0 }) + if b.calm { 1 } else { 0 } } }
fn stars_all() { let n = 0; for id in this.book.keys() { n += this.stars_of(id); } n }
fn is_open(water) { this.met() >= waters()[water].opens }
fn is_here(f, water, season, hour) { f.waters.contains(water) && f.seasons.contains(season) && f.hours.contains(hour) }
fn say(words) { this.note = words; this.note_time = 2.2; }

/* ---- Who swims by ---- */

fn somebody() {
    let list = []; let sum = 0.0; let float = content("floats")[this.float];
    for f in all_fish() {
        if !is_here(f, this.water, this.season, this.hour) { continue; }
        let twice = false; for s in this.shadows { if s.id == f.id { twice = true; } }
        // Somebody rare comes less, somebody new more, and nobody twice at once when there are others
        let much = (if f.rare { if float["does"] == "rare" { 0.8 } else { 0.4 } } else { 1.0 }) * (if this.book[f.id] == () { 1.6 } else { 0.8 }) * if twice { 0.12 } else { 1.0 };
        if this.wish != () && this.wish.id == f.id { much *= 1.8; }
        sum += much; list.push([f, sum]);
    }
    // After a few old friends, somebody new is sure to come when there is one
    if this.known >= 3 { let some = []; let seen = false; for s in this.shadows { if this.book[s.id] == () { seen = true; } } for one in list { if this.book[one[0].id] == () { some.push(one[0]); } } if some.len() > 0 && !seen { return pick(some); } }
    let at = random() * sum;
    for one in list { if at <= one[1] { return one[0]; } }
    list[list.len() - 1][0]
}
fn place_in(deep) { let z = [1.6, -2.2, -5.8][deep] - random() * [2.6, 2.8, 2.2][deep]; let x = (random() * 2.0 - 1.0) * (wide_at(z) - 0.6); [x, z] }
fn come_by(first) {
    let f = this.somebody();
    let to = place_in(f.deep);
    let side = if random(2) == 0 { 1.0 } else { -1.0 };
    let at = if first { place_in(f.deep) } else { [side * (wide_at(to[1]) + 2.5), to[1]] };
    let long = f.long[0] + (f.long[1] - f.long[0]) * random() * (0.35 + random() * 0.65);
    this.shadows.push(#{ id: f.id, long: long.round().to_int(), size: 0.5 + sqrt(long) * 0.075, deep: f.deep, x: at[0], z: at[1], to: to, turn: if to[0] > at[0] { 90.0 } else { -90.0 }, swim: random() * 6.0, does: "swim", shy: 0.0, rest: 0.0, pace: 0.7 });
}
fn go_to_water(n) {
    this.water = n; this.screen = "water"; this.shadows = []; this.line = (); this.photo = (); this.aiming = false; this.splashes = [];
    for i in 0..5 { this.come_by(true); }
    if this.wish == () { this.new_wish(); }
    if this.told.len() == 0 { this.tell("first"); }
    this.tell("water" + n);
}
// The hours go by when you nap, and a night's sleep brings the next season
fn nap() {
    this.last_hour = this.hour; this.dusk = 0.0;
    this.hour += 1;
    if this.hour > 3 { this.hour = 0; this.season = (this.season + 1) % 4; }
    this.line = (); this.aiming = false; this.shadows = [];
    for i in 0..5 { this.come_by(true); }
    sound("nap");
    this.say(if this.hour == 0 { season_name(this.season) + " is here!" } else { ["", "A fine day.", "The sun goes down.", "The stars are out."][this.hour] });
}

/* ---- Wishes: what somebody would like to see a picture of ---- */

fn wish_words(w) {
    switch w.kind {
        "who" => "A picture of " + fish_of(w.id).name,
        "long" => "Somebody longer than " + w.n + " cm",
        "hour" => counted(w.n, "visit") + " in the " + hour_name(w.hour),
        "look" => w.n + " with " + w.look,
        _ => w.n + " calm visits"
    }
}
fn new_wish() {
    let who = pick(content("wishers"));
    let kinds = if this.met() < 3 { ["who"] } else { ["who", "who", "long", "hour", "look", "calm"] };
    let w = #{ who: who, kind: pick(kinds), id: "", n: 0, got: 0, hour: 0, look: "" };
    switch w.kind {
        "who" => {
            // Somebody who lives in a water that's open, and the next hour or two bring them, when there's anybody new like that
            let all = []; let unmet = [];
            for f in all_fish() { let here = false; for i in 0..5 { if this.is_open(i) && f.waters.contains(i) { here = true; } } if here { all.push(f.id); if this.book[f.id] == () && f.seasons.contains(this.season) { unmet.push(f.id); } } }
            w.id = pick(if unmet.len() > 0 { unmet } else { all }); w.n = 1;
        }
        "long" => { w.n = 20 + random(3) * 10; }
        "hour" => { w.n = 2 + random(2); w.hour = (this.hour + random(2)) % 4; }
        "look" => { w.n = 2; w.look = pick(["stripes", "spots", "a hat"]); }
        _ => { w.n = 2 + random(2); }
    }
    this.wish = w;
}
fn wish_sees(p, f) {
    let w = this.wish; if w == () { return; }
    let yes = switch w.kind { "who" => p.id == w.id, "long" => p.long > w.n, "hour" => this.hour == w.hour, "look" => if w.look == "a hat" { f.wears != () } else { f.marks == w.look }, _ => p.calm };
    if !yes { return; }
    this.wish.got += 1;
    if w.kind == "long" || this.wish.got >= w.n { this.wishes += 1; this.photo.wish = pick(content("thanks")); this.photo.wisher = w.who; this.wish = (); }
}
fn hats_open() { min(1 + this.wishes / 2, content("hats").len()) }
fn floats_open() { let n = 0; for f in content("floats") { if this.met() >= f.opens { n += 1; } } n }

/* ---- The line ---- */

fn cast(x, z) {
    let z = limit(z, -8.4, 1.9); let x = limit(x, -(wide_at(z) - 0.3), wide_at(z) - 0.3);
    this.line = #{ does: "fly", x: x, z: z, t: 0.0, who: -1, dips: 0, wait: 0.0, tight: 0.0, most: 0.0, early: 0, tug: false, next: 0.0, warn: false, side: 0.0, hold: false };
    this.casts += 1; this.aiming = false;
    sound("cast");
}
fn splash(x, z, size) { this.splashes.push([x, z, 0.0, size]); }
fn landed() {
    let l = this.line; this.splash(l.x, l.z, 0.7); sound("plop");
    let scared = false; for s in this.shadows { if distance(s.x, s.z, l.x, l.z) < 0.75 { scared = true; } }
    for i in 0..this.shadows.len() {
        let s = this.shadows[i]; let far = distance(s.x, s.z, l.x, l.z);
        // Right on somebody's head is a fright. Close by makes them curious
        if far < 0.75 { s = flee(s, l.x, l.z, 4.0); this.say("Oh! A bit too close."); }
        else if far < 1.9 && scared { s.shy = max(s.shy, 2.5); }
        this.shadows[i] = s;
    }
    this.line.does = "wait"; this.line.wait = 0.0;
}
fn flee(s, x, z, shy) {
    let far = max(distance(s.x, s.z, x, z), 0.1);
    s.does = "swim"; s.pace = 2.6; s.shy = shy; s.rest = 0.0;
    let to_z = limit(s.z + (s.z - z) / far * 2.0, -8.6, 1.2);
    s.to = [limit(s.x + (s.x - x) / far * 3.0 + if s.x > x { 0.4 } else { -0.4 }, -(wide_at(to_z) - 0.4), wide_at(to_z) - 0.4), to_z];
    s
}
fn reach_of() { if content("floats")[this.float]["does"] == "far" { 3.4 } else { 2.7 } }
fn window_of() { if content("floats")[this.float]["does"] == "slow" { 1.7 } else { 1.25 } }

// A press while the float is out: at the right moment somebody holds on
fn pull_up() {
    let l = this.line;
    if l.does == "bite" {
        l.does = "reel"; l.t = 0.0; l.tug = false; l.next = 0.9 + random() * 0.8; l.warn = false; l.tight = 0.0; l.most = 0.0; l.hold = true;
        this.shadows[l.who].does = "held"; this.line = l;
        sound("hold"); this.splash(l.x, l.z, 1.2); return true;
    }
    if l.does == "nibble" {
        // Too soon. They come back for another look, but not for ever
        let s = this.shadows[l.who]; l.early += 1;
        if l.early > 1 { this.shadows[l.who] = flee(s, l.x, l.z, 6.0); l.does = "wait"; l.who = -1; l.early = 0; l.wait = 0.0; this.say("Shy one. Wait till it goes under."); }
        else { l.dips = 1 + random(2); l.next = 1.3; this.say("Not yet!"); }
        this.line = l; sound("tick"); return true;
    }
    if l.does == "wait" || l.does == "fly" { this.free_all(); this.line = (); sound("tick"); return true; }
    false
}
fn free_all() { for i in 0..this.shadows.len() { if this.shadows[i].does != "swim" { this.shadows[i].does = "swim"; this.shadows[i].pace = 0.7; } } }

fn holds() { this.line.hold || held(" ") || held("Enter") || fingers().len() > 0 }

fn line_frame(seconds) {
    if this.line == () { return; }
    let l = this.line; l.t += seconds;
    if l.does == "fly" { this.line = l; if l.t >= 0.6 { this.landed(); } return; }
    if l.does == "wait" {
        l.wait += seconds;
        if l.who < 0 {
            // The closest one who's curious comes over
            let best = this.reach_of() + min(l.wait * 0.1, 1.6);
            for i in 0..this.shadows.len() { let s = this.shadows[i]; if s.shy > 0.0 || s.does != "swim" { continue; } let far = distance(s.x, s.z, l.x, l.z); if far < best { best = far; l.who = i; } }
            if l.who >= 0 { this.shadows[l.who].does = "come"; this.shadows[l.who].pace = 1.3; }
        } else {
            let s = this.shadows[l.who];
            if distance(s.x, s.z, l.x, l.z) < s.size * 0.55 + 0.1 { l.does = "nibble"; l.dips = random(3); l.next = 0.5 + random() * 0.8; }
        }
        this.line = l; return;
    }
    if l.does == "nibble" {
        l.next -= seconds;
        if l.next <= 0.0 {
            if l.dips > 0 { l.dips -= 1; l.next = 0.75 + random() * 0.8; sound("nibble"); l.t = 0.0; }
            else { l.does = "bite"; l.next = this.window_of(); l.t = 0.0; sound("bite"); this.splash(l.x, l.z, 1.0); }
        }
        this.line = l; return;
    }
    if l.does == "bite" {
        l.next -= seconds;
        if l.next <= 0.0 { this.shadows[l.who] = flee(this.shadows[l.who], l.x, l.z, 5.0); this.shadows[l.who].pace = 1.2; l.does = "wait"; l.who = -1; l.wait = 0.0; l.early = 0; this.say("It let go. It'll be back."); }
        this.line = l; return;
    }
    // Coming in: hold to reel, and let go while it tugs
    let s = this.shadows[l.who]; let f = fish_of(s.id);
    let pulls = this.holds();
    if !held(" ") && !held("Enter") && fingers().len() == 0 { l.hold = false; }
    l.next -= seconds; l.warn = !l.tug && l.next < 0.4;
    if l.next <= 0.0 { l.tug = !l.tug; l.next = if l.tug { 0.6 + random() * 0.5 + f.pull * 0.3 } else { 1.1 + random() * 1.2 }; if l.tug { sound("tug"); l.side = if random(2) == 0 { 1.0 } else { -1.0 }; this.splash(l.x, l.z, 1.0); } }
    let to = home(); let far = max(distance(l.x, l.z, to[0], to[1] - 0.6), 0.01);
    let way = 0.0;
    if l.tug { l.tight += if pulls { (0.78 + f.pull * 0.7) * seconds } else { -0.4 * seconds }; way = if pulls { 0.0 } else { -0.55 }; }
    else if pulls { l.tight += 0.06 * seconds; way = 2.5 - f.pull * 0.7; } else { l.tight -= 0.55 * seconds; way = -0.12; }
    l.tight = max(l.tight, 0.0); l.most = max(l.most, l.tight);
    l.x += (to[0] - l.x) / far * way * seconds + if l.tug { l.side * 1.1 * seconds } else { 0.0 };
    l.z = limit(l.z + (to[1] - 0.6 - l.z) / far * way * seconds, -8.8, 5.0);
    l.x = limit(l.x, -(wide_at(l.z) - 0.3), wide_at(l.z) - 0.3);
    s.x = l.x; s.z = l.z; s.swim += seconds * if l.tug { 26.0 } else { 9.0 };
    s.turn = if l.tug { l.side * 90.0 } else { atan(to[0] - l.x, to[1] - l.z) * 57.29578 };
    this.shadows[l.who] = s; this.line = l;
    if l.tight >= 1.0 {
        this.shadows[l.who] = flee(s, to[0], to[1], 7.0); this.line = (); this.slips += 1;
        sound("slip"); this.splash(s.x, s.z, 1.4); this.say(pick(content("slips")));
        return;
    }
    if far < 0.5 { this.take_picture(); }
}

fn take_picture() {
    let l = this.line; let s = this.shadows[l.who]; let f = fish_of(s.id);
    let big = s.long >= f.long[0] + (f.long[1] - f.long[0]) * 0.55; let calm = l.most < 0.45;
    let was = this.book[s.id]; let before = this.stars_of(s.id); let had = this.met();
    let b = if was == () { #{ n: 0, best: 0, big: false, calm: false, fresh: true } } else { was };
    b.n += 1; b.best = max(b.best, s.long); b.big = b.big || big; b.calm = b.calm || calm;
    this.book[s.id] = b; this.visits += 1; this.known = if was == () { 0 } else { this.known + 1 };
    this.photo = #{ id: s.id, long: s.long, calm: calm, big: big, fresh: was == (), stars: this.stars_of(s.id), before: before, t: 0.0, wish: "", wisher: "", opens: "" };
    this.wish_sees(this.photo, f);
    // A new water, or a new float
    for w in waters() { if had < w.opens && this.met() >= w.opens { this.photo.opens = w.name + " is open!"; } }
    for w in content("floats") { if had < w.opens && this.met() >= w.opens && this.photo.opens == "" { this.photo.opens = "A new float: " + w.name; } }
    this.shadows.remove(l.who); this.line = ();
    this.screen = "photo"; sound("photo");
    if was == () { sound("new"); }
}
fn let_go() {
    this.screen = "water"; this.photo = (); this.splash(home()[0], home()[1] - 1.2, 1.5); sound("plop");
    this.come_by(false);
    if this.wish == () { this.new_wish(); }
    let n = this.met();
    if n >= all_fish().len() { this.tell("all"); } else if n >= 20 { this.tell("half"); } else if n >= 1 { this.tell("one"); }
}

/* ---- Time ---- */

fn on_frame(seconds) {
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    this.note_time = max(this.note_time - seconds, 0.0);
    this.dusk = min(this.dusk + seconds * 0.6, 1.0);
    if this.screen == "photo" { this.photo.t += seconds; return true; }
    if this.screen != "water" { return false; }
    let left = []; for s in this.splashes { s[2] += seconds; if s[2] < 0.9 { left.push(s); } } this.splashes = left;
    // Keys move the mark
    let dx = 0.0; let dz = 0.0;
    if held("ArrowLeft") { dx -= 1.0; } if held("ArrowRight") { dx += 1.0; } if held("ArrowUp") { dz -= 1.0; } if held("ArrowDown") { dz += 1.0; }
    if (dx != 0.0 || dz != 0.0) && this.line == () { this.keys = true; let z = limit(this.mark[1] + dz * seconds * 4.5, -8.4, 1.9); this.mark = [limit(this.mark[0] + dx * seconds * 4.5, -(wide_at(z) - 0.3), wide_at(z) - 0.3), z]; }
    for i in 0..this.shadows.len() { this.shadows[i] = this.swim(this.shadows[i], seconds); }
    this.line_frame(seconds);
    true
}
fn swim(s, seconds) {
    s.shy = max(s.shy - seconds, 0.0);
    if s.does == "held" { return s; }
    let to = s.to;
    if s.does == "come" { let l = this.line; if l == () { s.does = "swim"; return s; } to = [l.x, l.z]; }
    let far = distance(s.x, s.z, to[0], to[1]);
    let near = if s.does == "come" { s.size * 0.5 } else { 0.15 };
    if far < near {
        if s.does == "swim" { s.rest -= seconds; s.pace = 0.7; if s.rest <= 0.0 { s.to = place_in(s.deep); s.rest = 0.4 + random() * 1.6; } }
        s.swim += seconds * 3.0;
        return s;
    }
    let want = atan(to[0] - s.x, to[1] - s.z) * 57.29578;
    let by = want - s.turn; while by > 180.0 { by -= 360.0; } while by < -180.0 { by += 360.0; }
    s.turn += limit(by, -200.0 * seconds, 200.0 * seconds);
    let far_now = min(s.pace * seconds, far);
    s.x += (to[0] - s.x) / far * far_now; s.z += (to[1] - s.z) / far * far_now; s.swim += seconds * (3.0 + s.pace * 5.0);
    s
}

/* ---- Pressing things ---- */

fn water_spots() { let all = []; for i in 0..5 { all.push(#{ id: "water" + i, x: 0.05, y: 0.2 + i * 0.215, w: 0.9, h: 0.195, label: if this.is_open(i) { waters()[i].name + ", " + this.met_in(i) + " of " + this.all_in(i) + " met" } else { waters()[i].name + ", opens when you've met " + waters()[i].opens } }); } all }
fn all_in(w) { let n = 0; for f in all_fish() { if f.waters[0] == w { n += 1; } } n }
fn met_in(w) { let n = 0; for f in all_fish() { if f.waters[0] == w && this.book[f.id] != () { n += 1; } } n }
fn page_fish() { let all = []; for f in all_fish() { if f.waters[0] == this.page { all.push(f); } } all }
fn spots() {
    let h = view_height();
    if this.talking() { return talk_spots(); }
    if this.screen == "photo" { return [#{ id: "go", x: 0.2, y: h - 0.2, w: 0.6, h: 0.14, label: "Let " + fish_of(this.photo.id).name + " go" }]; }
    if this.screen == "map" { let all = []; for s in this.water_spots() { let i = parse_int(s.id.sub_string(5)); if this.is_open(i) { all.push(s); } } all.push(#{ id: "book", x: 0.05, y: h - 0.2, w: 0.9, h: 0.14, label: "Your book" }); return all; }
    if this.screen == "book" {
        let all = [];
        if this.page < 5 { let list = this.page_fish(); for i in 0..list.len() { all.push(#{ id: "see " + list[i].id, x: 0.05 + (i % 2) * 0.46, y: 0.19 + (i / 2) * 0.255, w: 0.44, h: 0.24, label: if this.book[list[i].id] == () { "Somebody you haven't met. " + this.when_words(list[i]) } else { list[i].name + ", " + this.stars_of(list[i].id) + " of 3 stars" } }); } }
        else {
            for i in 0..this.floats_open() { all.push(#{ id: "float" + i, x: 0.05 + (i % 3) * 0.305, y: 0.27 + (i / 3) * 0.23, w: 0.29, h: 0.21, label: content("floats")[i].name + ", " + content("floats")[i].says + if this.float == i { ", chosen" } else { "" } }); }
            for i in 0..this.hats_open() { all.push(#{ id: "hat" + i, x: 0.05 + (i % 4) * 0.2275, y: 0.86 + (i / 4) * 0.2, w: 0.215, h: 0.185, label: (if i == 0 { "No hat" } else { worn_name(content("hats")[i]) }) + if this.hat == i { ", chosen" } else { "" } }); }
        }
        all.push(#{ id: "before", x: 0.03, y: 0.03, w: 0.13, h: 0.13, label: "The page before" });
        all.push(#{ id: "after", x: 0.84, y: 0.03, w: 0.13, h: 0.13, label: "The next page" });
        all.push(#{ id: "close", x: 0.2, y: h - 0.16, w: 0.6, h: 0.125, label: "Close the book" });
        return all;
    }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map of waters" }, #{ id: "book", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "Your book, " + this.met() + " met" }];
    if this.line == () { all.push(#{ id: "nap", x: 0.03, y: h - 0.17, w: 0.27, h: 0.13, label: if this.hour == 3 { "Sleep until the morning, in " + season_name((this.season + 1) % 4).to_lower() } else { "Nap until " + ["", "the day", "the evening", "the night"][this.hour + 1] } }); }
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    sound("tap");
    if id.starts_with("water") { let n = parse_int(id.sub_string(5)); if this.is_open(n) { this.go_to_water(n); return "keep"; } return false; }
    if id.starts_with("see ") { let who = id.sub_string(4); this.looking = if this.looking == who { "" } else { who }; return "keep"; }
    if id.starts_with("float") { this.float = parse_int(id.sub_string(5)); return "keep"; }
    if id.starts_with("hat") { this.hat = parse_int(id.sub_string(3)); return "keep"; }
    switch id {
        "go" => this.let_go(),
        "map" => { this.free_all(); this.line = (); this.aiming = false; this.screen = "map"; }
        "book" => { this.free_all(); this.line = (); this.aiming = false; this.page = if this.screen == "water" { this.water } else { this.page }; this.from = this.screen; this.screen = "book"; this.looking = ""; }
        "close" => { this.screen = if this.from == "water" && this.shadows.len() > 0 { "water" } else { "map" }; }
        "before" => { this.page = (this.page + 5) % 6; this.looking = ""; }
        "after" => { this.page = (this.page + 1) % 6; this.looking = ""; }
        "nap" => this.nap(),
        _ => return false
    }
    "keep"
}
fn aim_at(x, y) { let at = on_ground(x, y, 0); if at == () { return; } let z = limit(at.z, -8.4, 1.9); this.mark = [limit(at.x, -(wide_at(z) - 0.3), wide_at(z) - 0.3), z]; }
fn on_press(x, y) {
    if this.screen != "water" || this.talking() { return false; }
    this.keys = false;
    if this.line != () { if this.line.does == "reel" { return true; } return this.pull_up(); }
    look_here(); this.aim_at(x, y); this.aiming = true; true
}
fn on_move(x, y) { if this.aiming { look_here(); this.aim_at(x, y); return true; } false }
fn on_release(x, y) { if this.aiming && this.line == () { this.cast(this.mark[0], this.mark[1]); return true; } this.aiming = false; false }
fn on_key(key) {
    if this.talk_key(key) { return true; }
    let act = key == " " || key == "Enter";
    if this.screen == "photo" { return if act { this.on_spot("go") } else { false }; }
    if this.screen == "book" { return if key == "Escape" || key == "b" { this.on_spot("close") } else { false }; }
    if this.screen == "map" { return if key == "b" { this.on_spot("book") } else { false }; }
    if act { this.keys = true; if this.line == () { this.cast(this.mark[0], this.mark[1]); return true; } if this.line.does != "reel" { return this.pull_up(); } return true; }
    if key == "b" { return this.on_spot("book"); }
    if key == "n" && this.line == () { return this.on_spot("nap"); }
    if key == "Escape" { return this.on_spot("map"); }
    is_steering(key)
}
fn status() {
    if this.screen == "photo" { return fish_of(this.photo.id).name + ", " + this.photo.long + " cm. " + this.photo.stars + " of 3 stars"; }
    let now = season_name(this.season) + ", " + hour_name(this.hour) + ". Met " + this.met() + " of " + all_fish().len();
    if this.screen != "water" { return now; }
    let l = this.line;
    waters()[this.water].name + ". " + now + ". " + if l == () { "Choose where to cast" } else { switch l.does { "nibble" => "Somebody's nibbling. Wait", "bite" => "It went under! Press now", "reel" => if l.tug || l.warn { "It tugs! Let go" } else { "Hold to bring it in" }, _ => "Waiting" } }
}
fn finished() { false }
fn share() { if this.met() > 0 { "I've met " + this.met() + " of " + all_fish().len() + " goos in Goo Fishing!" } else { "" } }

fn list_words(list, names) {
    if list.len() == 4 { return ""; }
    let words = ""; for i in 0..list.len() { words += (if i == 0 { "" } else if i == list.len() - 1 { " or " } else { ", " }) + names[list[i]]; }
    words
}
fn when_words(f) {
    let a = list_words(f.seasons, ["spring", "summer", "autumn", "winter"]); let b = list_words(f.hours, ["in the morning", "by day", "in the evening", "at night"]);
    ["Near the shore", "Halfway out", "Far out"][f.deep] + (if a == "" && b == "" { ", any time" } else { "" }) + (if a == "" { "" } else { ", in " + a }) + (if b == "" { "" } else { ", " + b }) + "."
}

/* ---- The demo ---- */

// Some are met already, and so more waters are open
fn watch_start() {
    this.hush();
    let some = shuffled(all_fish()).extract(0, 14 + random(16));
    for f in some { this.book[f.id] = #{ n: 1 + random(4), best: f.long[0] + random(6), big: random(3) == 0, calm: random(2) == 0, fresh: false }; }
    this.wishes = 4; this.hour = random(4); this.season = random(4); this.float = random(this.floats_open()); this.hat = 1 + random(2);
    let open = 0; for i in 0..5 { if this.is_open(i) { open = i; } }
    this.go_to_water(random(open + 1)); this.hush();
    this.plan = shuffled(["nap", "book", "map"]);
}
fn seen_mark(x, z) { look_here(); let at = on_screen(x, 0.0, z); [at.x, at.y] }
fn next_press() {
    let l = this.line;
    if this.screen == "photo" { if this.photo.t < 3.0 { return (); } this.shot = true; return #{ act: ["spot", "go"], aim: 0.5, rest: 0.8 }; }
    if this.screen == "book" {
        // Who else could be met here
        for f in this.page_fish() { if this.looked != true && this.book[f.id] == () { this.looked = true; return #{ act: ["spot", "see " + f.id], aim: 1.4, rest: 2.4 }; } }
        this.looked = true;
        return #{ act: ["spot", "close"], aim: 0.8, rest: 0.6 };
    }
    if this.screen == "map" { let to = 0; for i in 0..5 { if this.is_open(i) && i != this.water { to = i; } } return #{ act: ["spot", "water" + to], aim: 1.2, rest: 0.8 }; }
    if l != () {
        let at = this.seen_mark(l.x, l.z);
        switch l.does {
            "bite" => { return #{ act: ["keep", at[0], at[1]], aim: 0.05, rest: 0.05 }; }
            "wait" => { if l.who < 0 && l.wait > 9.0 { return #{ act: ["press", at[0], at[1]], aim: 0.4, rest: 0.5 }; } }
            // Held to reel, and let go as soon as it's about to tug
            "reel" => { return if l.tug || l.warn { ["lift", 0.05] } else { #{ act: ["keep", at[0], at[1]], aim: 0.0, rest: 0.05 } }; }
        }
        return ();
    }
    if this.shot == true {
        // Between friends there's time for a nap, the book, or another water
        this.shot = false;
        if this.plan.len() == 0 { return "next"; }
        this.looked = false;
        return #{ act: ["spot", this.plan.pop()], aim: 0.8, rest: 1.0 };
    }
    // The float goes near somebody, best of all somebody new, but not on anybody's head
    let best = (); let most = -99.0;
    for s in this.shadows { if s.shy > 0.0 || s.does != "swim" { continue; } for i in 0..8 {
        let x = s.x + sin(i * 0.785) * 1.25; let z = limit(s.z + cos(i * 0.785) * 1.25, -8.0, 1.2);
        if abs(x) > wide_at(z) - 0.4 { continue; }
        let good = (if this.book[s.id] == () { 6.0 } else { 0.0 }) + (if this.wish != () && this.wish.id == s.id { 4.0 } else { 0.0 }) - distance(x, z, s.to[0], s.to[1]) * 0.3;
        for o in this.shadows { let far = distance(o.x, o.z, x, z); if far < 1.15 { good -= 20.0; } }
        if good > most { most = good; best = [x, z]; }
    } }
    if best == () || most < -10.0 { return (); }
    let from = this.seen_mark(this.mark[0], this.mark[1]); let to = this.seen_mark(best[0], best[1]);
    #{ act: ["pull", from[0], from[1], to[0], to[1]], aim: 0.4, rest: 0.4 }
}

/* ---- Drawing ---- */

fn look_here() { camera(0, 6.6, 10.6, 0, 0.35, -2.0, 36); }
fn blend(list, part) { mix(list[0], list[1], part) }

fn draw() {
    if this.screen == "map" { this.draw_waters(); this.draw_talk(); return; }
    if this.screen == "book" { this.draw_book(); return; }
    let w = waters()[this.water];
    look_here();
    this.draw_air(w);
    this.draw_land(w);
    this.draw_water(w);
    if this.screen == "photo" { this.draw_photo(); return; }
    this.draw_line(w);
    this.draw_you();
    this.draw_words(w);
    this.draw_talk();
}

// The light of the hour, which slides over from the one before
fn draw_air(w) {
    let all = content("skies"); let a = all[this.last_hour]; let b = all[this.hour]; let part = this.dusk;
    let at = |i| a[1][i] + (b[1][i] - a[1][i]) * part;
    let top = mix(a[0][0], b[0][0], part); let low = mix(a[0][1], b[0][1], part);
    if w.kind == "gloom" { top = mix(top, "#2a1650", 0.55); low = mix(low, "#8a5ac0", 0.5); }
    sky(top, low); haze(low, 24, 62);
    sunlight(at.call(0), at.call(1), at.call(2), at.call(3));
}
fn is_night() { this.hour == 3 }

fn leaves_of(kind, season) {
    switch kind {
        "gloom" => ["#8a62c0", "#7a52b0", "#a0508a", "#c0b0e0"][season],
        "peak" => ["#5fae7a", "#4a9a68", "#4f8f62", "#6fb0a8"][season],
        "bay" => ["#6cc85a", "#4fb848", "#86b84a", "#7fae6a"][season],
        _ => ["#9ede56", "#58b83f", "#f08a30", "#8fc4cc"][season]
    }
}

fn draw_land(w) {
    let name = "land" + this.water + this.season; let s = this.season;
    if model(name) {
        let g = w.ground[s]; let leaf = leaves_of(w.kind, s);
        // The far shore, which bends around, and the banks beside the water
        solid_block(#{ x: 0, y: -0.7, z: -21, w: 60, h: 2.2, d: 22, round: 0.5, color: g, look: if w.kind == "bay" { "sand" } else { "grass" } });
        for i in 0..11 { let a = (i - 5) * 0.21; solid_ball(#{ x: sin(a) * 9.5, y: -0.25, z: -1.6 - cos(a) * 9.0, w: 3.4, h: 1.5 + luck(i) * 0.5, d: 2.6, color: g, look: if w.kind == "bay" { "sand" } else { "grass" } }); }
        for side in [-1, 1] { for i in 0..8 { let z = 5.0 - i * 1.7; solid_ball(#{ x: side * (wide_at(z) + 1.25), y: -0.3, z: z, w: 2.9, h: 1.2 + luck(i + 20) * 0.4, d: 2.6, color: g, look: if w.kind == "bay" { "sand" } else { "grass" } }); } }
        // Hills behind
        for i in 0..5 { solid_ball(#{ x: (i - 2) * 9.0, y: -1.0, z: -30 - luck(i + 7) * 5.0, w: 15, h: 8 + luck(i) * 7.0, d: 9, color: mix(g, if w.kind == "peak" { "#dfeeff" } else { leaf }, 0.35) }); }
        for i in 0..14 {
            let side = if i % 2 == 0 { 1.0 } else { -1.0 }; let far = i / 2;
            let z = if i < 8 { 1.0 - far * 2.6 } else { -11.5 - luck(i) * 3.0 }; let x = if i < 8 { side * (wide_at(z) + 2.0 + luck(i + 40) * 1.2) } else { (i - 10.5) * 2.7 };
            let big = 0.75 + luck(i + 60) * 0.5;
            switch w.kind {
                "meadow" => solid_tree(#{ x: x, y: 0.2, z: z, w: 2.1 * big, h: 2.8 * big, color: mix(leaf, "#ffffff", luck(i) * 0.15), trunk: "#8a5a3c", seed: i + 1 }),
                "peak" => { solid_tree(#{ x: x, y: 0.2, z: z, w: 1.8 * big, h: 3.6 * big, color: leaf, trunk: "#6a4a3c", seed: i + 1, kind: "pine" }); if s == 3 { solid_ball(#{ x: x, y: 0.35, z: z + 0.4, w: 2.0, h: 0.5, d: 1.3, color: "#ffffff" }); } }
                "canyon" => if i % 3 == 0 { solid_can(#{ x: x, y: 0.9 * big, z: z, w: 1.9 * big, h: 2.4 * big, top: 0.8, round: 0.15, color: "#d9743c", look: "stone" }); solid_can(#{ x: x + 0.1, y: 2.3 * big, z: z, w: 1.3 * big, h: 1.0 * big, top: 0.85, round: 0.12, color: "#eb9a5a", look: "stone" }); } else { grow_cactus(x, 0.25, z, 0.55 * big, 1.7 * big, ["#5fae5a", "#4c9e54", "#7a9a4a", "#8fb09a"][s], i + 2); },
                "gloom" => if i % 3 == 0 { grow_crystals(x, 0.3, z, 0.9 * big, ["#ff8ae0", "#b06aff", "#ff9a5a", "#9fd8ff"][s], "glow"); } else { grow_glowcap(x, 0.25, z, 0.9 * big, 1.6 * big, side * 0.2, "#d8c8f0", leaf, "plain"); },
                _ => if i < 8 { grow_palm(x, 0.2, z, 0.9 * big, 2.8 * big, -side * 0.7); } else { solid_block(#{ x: x, y: 0.5, z: z - 1.0, w: 1.6 * big, h: 1.2 * big, d: 1.3, round: 0.3, turn: luck(i) * 80.0, color: "#b8a898", look: "rock", seed: i }); }
            }
        }
        // Reeds, stones, and flowers at the edge
        for i in 0..18 {
            let side = if i % 2 == 0 { 1.0 } else { -1.0 }; let z = 3.4 - i * 0.62; let x = side * (wide_at(z) + 0.12 + luck(i + 80) * 0.25);
            if w.kind == "bay" { if i % 3 == 0 { solid_ball(#{ x: x, y: 0.12, z: z, w: 0.34, h: 0.2, d: 0.3, color: ["#ffb0c0", "#ffffff", "#ffd27a"][i % 3] }); } }
            else if i % 3 == 0 { solid_block(#{ x: x, y: 0.05, z: z, w: 0.6, h: 0.45, d: 0.5, round: 0.18, turn: i * 40.0, color: if w.kind == "canyon" { "#c9713f" } else { "#9aa0b4" }, look: "rock", seed: i }); }
            else { for k in 0..3 { solid_stalk(#{ x: x + (k - 1) * 0.13, y: -0.1, z: z + (k % 2) * 0.15, w: 0.055, h: 0.8 + luck(i + k * 9) * 0.6, top: 0.4, lean_x: (k - 1) * 0.12, color: if s == 2 { "#c9a050" } else if s == 3 { "#b8b8a0" } else { mix(leaf, "#3f8f4a", 0.75) } }); if k == 1 { solid_can(#{ x: x, y: 0.95 + luck(i + 9) * 0.4, z: z + 0.15, w: 0.12, h: 0.3, round: 0.06, color: if w.kind == "gloom" { "#e07aff" } else { "#8a5236" } }); } } }
        }
        this.draw_sight(w.kind);
        // The jetty you sit on
        for i in 0..6 { solid_block(#{ x: home()[0], y: 0.22, z: 6.6 - i * 0.38, w: 1.5, h: 0.1, d: 0.34, round: 0.03, color: if i % 2 == 0 { "#a8714a" } else { "#9c6640" }, look: "wood" }); }
        for x in [-0.65, 0.65] { for z in [4.8, 6.2] { solid_can(#{ x: home()[0] + x, y: 0.05, z: z, w: 0.17, h: 0.8, round: 0.05, color: "#7a4e32", look: "wood" }); } }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    if w.kind == "meadow" { for i in 0..4 { solid_block(#{ x: -4.3, y: 5.0, z: -15.2, w: 0.45, h: 4.4, d: 0.06, round: 0.02, roll: i * 45.0 + this.time * 14.0, color: "#fff6e4" }); } }
    if w.kind == "bay" && this.is_night() { solid_ball(#{ x: 4.6, y: 5.4, z: -14, size: 0.9, color: "#fff2a0", look: "glow" }); }
}

// What each water is known by
fn draw_sight(kind) {
    switch kind {
        "meadow" => { solid_can(#{ x: -4.3, y: 2.4, z: -16.3, w: 2.5, h: 4.8, top: 0.7, round: 0.1, color: "#fff4e2" }); solid_can(#{ x: -4.3, y: 5.5, z: -16.3, w: 2.3, h: 1.4, top: 0.1, round: 0.05, color: "#e2574c" }); }
        "canyon" => { for side in [-1, 1] { solid_block(#{ x: 1.0 + side * 2.6, y: 2.0, z: -17, w: 1.7, h: 5.0, d: 2.0, round: 0.4, color: "#dd7a42", look: "stone" }); } solid_block(#{ x: 1.0, y: 4.8, z: -17, w: 7.2, h: 1.4, d: 2.1, round: 0.5, color: "#e98d50", look: "stone" }); }
        "peak" => { for i in 0..3 { solid_can(#{ x: (i - 1) * 7.5, y: 3.4 + (i % 2) * 1.6, z: -24, w: 11, h: 9 + (i % 2) * 3.0, top: 0.02, sides: 6, color: "#8fa8d0", look: "stone" }); solid_can(#{ x: (i - 1) * 7.5, y: 6.1 + (i % 2) * 2.8, z: -23.95, w: 4.9, h: 4.0 + (i % 2) * 1.2, top: 0.02, sides: 6, color: "#ffffff" }); } }
        "gloom" => for i in 0..3 { let x = (i - 1) * 3.0; let h = if i == 1 { 5.2 } else { 3.8 }; solid_can(#{ x: x, y: h / 2.0, z: -16, w: 1.9, h: h, round: 0.05, color: "#6a5890", look: "stone" }); solid_can(#{ x: x, y: h + 0.9, z: -16, w: 2.3, h: 2.0, top: 0.0, color: "#b03a80" }); solid_block(#{ x: x, y: h * 0.72, z: -15.03, w: 0.4, h: 0.7, d: 0.1, round: 0.1, color: "#ffd86a", look: "glow" }); if i < 2 { solid_block(#{ x: x + 1.5, y: 1.3, z: -16, w: 2.2, h: 2.8, d: 0.9, color: "#5c4b80", look: "stone" }); } },
        _ => { for i in 0..4 { solid_can(#{ x: 4.6, y: 0.9 + i * 1.1, z: -14, w: 1.5 - i * 0.14, h: 1.1, top: 0.92, color: if i % 2 == 0 { "#ffffff" } else { "#f0564a" } }); } solid_can(#{ x: 4.6, y: 5.0, z: -14, w: 1.3, h: 0.18, round: 0.05, color: "#3a4a6a" }); solid_can(#{ x: 4.6, y: 6.1, z: -14, w: 1.2, h: 0.7, top: 0.1, color: "#f0564a" }); }
    }
}

fn draw_water(w) {
    let deep = if this.is_night() { mix(w.deep, "#050a20", 0.45) } else { w.deep };
    solid_block(#{ x: 0, y: -1.6, z: -2, w: 60, h: 0.6, d: 24, color: deep });
    // Everybody's shadow lies under the top of the water, and is as long as they are
    for s in this.shadows {
        if s.does == "held" { continue; }
        let far = if this.line != () && this.line.does == "bite" && this.shadows[this.line.who].id == s.id { 0.1 } else { 0.0 };
        solid_fish(#{ x: s.x, y: -0.32 + far, z: s.z, size: s.size * 1.25, color: mix(deep, "#000010", 0.55), mark: mix(deep, "#000010", 0.4), pattern: "plain", turn: s.turn, swim: s.swim });
    }
    solid_block(#{ x: 0, y: -0.25, z: -2, w: 60, h: 0.5, d: 24, color: fade(w.water, 0.42), look: "water", flow: this.time * 0.35 });
    for s in this.splashes {
        let part = s[2] / 0.9;
        for i in 0..2 { let size = (0.3 + part * 1.1 + i * 0.25) * s[3]; solid_can(#{ x: s[0], y: 0.012 + i * 0.004, z: s[1], w: size, h: 0.012, color: fade("#ffffff", (1.0 - part) * 0.3) }); }
        for i in 0..6 { let a = i * 1.047 + s[0]; let out = part * 0.7 * s[3]; solid_ball(#{ x: s[0] + sin(a) * out, y: max(part * (1.0 - part) * 3.2 * s[3], 0.02), z: s[1] + cos(a) * out, size: 0.13 * s[3] * (1.0 - part * 0.6), color: fade("#ffffff", 0.85) }); }
    }
    // Lily pads, floes, and lights that say which water and which season it is
    let s = this.season;
    for i in 0..6 {
        let side = if i % 2 == 0 { 1.0 } else { -1.0 }; let z = 1.8 - i * 1.75; let x = side * (wide_at(z) - 0.35 - luck(i + 5) * 0.4); let bob = wave(0.8, i) * 0.02;
        if s == 3 && w.kind != "bay" && w.kind != "canyon" { solid_block(#{ x: x, y: 0.02 + bob, z: z, w: 1.0, h: 0.16, d: 0.8, turn: i * 50.0, round: 0.07, color: "#eef8ff" }); }
        else if w.kind == "meadow" || w.kind == "peak" { solid_can(#{ x: x, y: 0.03 + bob, z: z, w: 0.75, h: 0.04, round: 0.02, color: "#4fae54" }); if i % 3 == 0 && s < 2 { solid_star(#{ x: x, y: 0.13 + bob, z: z, w: 0.4, h: 0.4, d: 0.12, tilt: -90, color: "#ffd0e6" }); solid_ball(#{ x: x, y: 0.2 + bob, z: z, size: 0.13, color: "#ffd84a" }); } }
        else if w.kind == "gloom" { solid_ball(#{ x: x, y: 0.5 + wave(0.6, i * 2) * 0.25, z: z, size: 0.14, color: "#ffe28a", look: "glow" }); }
    }
    if this.is_night() { for i in 0..9 { solid_ball(#{ x: (luck(i + 11) - 0.5) * 9.0 + wave(0.35, i) * 0.6, y: 0.7 + luck(i) * 1.5 + wave(0.5, i * 3) * 0.3, z: 2.5 - luck(i + 31) * 11.0, size: 0.075, color: "#fff6a0", look: "glow" }); } }
    else if s == 0 || s == 2 { let c = if s == 0 { "#ffc4dc" } else { "#ee8a3a" }; for i in 0..9 { let fall = (this.time * 0.09 + luck(i + 50)) % 1.0; solid_ball(#{ x: (luck(i + 11) - 0.5) * 9.0 + wave(0.7, i) * 0.5, y: 4.2 - fall * 4.2, z: 2.0 - luck(i + 31) * 10.0, w: 0.17, h: 0.03, d: 0.11, turn: this.time * 60.0 + i * 40.0, tilt: 25, color: c }); } }
    else if s == 3 && w.kind != "canyon" && w.kind != "bay" { for i in 0..16 { let fall = (this.time * 0.12 + luck(i + 50)) % 1.0; solid_ball(#{ x: (luck(i + 11) - 0.5) * 9.0 + wave(0.5, i) * 0.4, y: 5.0 - fall * 5.0, z: 3.5 - luck(i + 31) * 11.0, size: 0.08, color: "#ffffff" }); } }
}

fn stick(a, b, wide, color) {
    let dx = b[0] - a[0]; let dy = b[1] - a[1]; let dz = b[2] - a[2]; let long = sqrt(dx * dx + dy * dy + dz * dz);
    if long < 0.01 { return; }
    solid_block(#{ x: (a[0] + b[0]) / 2.0, y: (a[1] + b[1]) / 2.0, z: (a[2] + b[2]) / 2.0, w: wide, h: wide, d: long, round: wide * 0.4, turn: atan(dx, dz) * 57.29578, tilt: -atan(dy, distance(0, 0, dx, dz)) * 57.29578, color: color });
}
fn hero_wears() { if this.hat == 0 { [] } else { [content("hats")[this.hat]] } }
fn tip() { let l = this.line; let bend = if l != () && l.does == "reel" { 0.12 + l.tight * 0.45 } else { 0.0 }; [home()[0] - 0.12, 2.0 - bend * 0.9, home()[1] - 0.95 - bend * 0.5] }
fn draw_you() {
    let l = this.line; let h = home();
    let mood = if l == () { "happy" } else { switch l.does { "nibble" => "surprised", "bite" => "surprised", "reel" => if l.tug { "worried" } else { "joy" }, _ => "happy" } };
    solid_goo(#{ name: "you", x: h[0], y: 0.27, z: h[1] + 0.75, size: 0.95, color: "hero", mood: mood, turn: 180, wears: this.hero_wears() });
    let to = this.tip(); let hand = [h[0] - 0.4, 0.7, h[1] + 0.45]; let mid = [(hand[0] + to[0]) / 2.0, (hand[1] + to[1]) / 2.0 + 0.16, (hand[2] + to[2]) / 2.0];
    stick(hand, mid, 0.075, "#8a5236"); stick(mid, to, 0.05, "#c98a50");
    solid_ball(#{ x: hand[0], y: hand[1], z: hand[2], size: 0.2, color: "hero" });
}
fn draw_float(x, y, z, big) {
    let kind = content("floats")[this.float].name;
    switch kind {
        "Duck" => { solid_ball(#{ x: x, y: y + 0.06 * big, z: z, w: 0.36 * big, h: 0.24 * big, d: 0.42 * big, color: "#ffd83a" }); solid_ball(#{ x: x, y: y + 0.25 * big, z: z + 0.1 * big, size: 0.23 * big, color: "#ffd83a" }); solid_can(#{ x: x, y: y + 0.23 * big, z: z + 0.25 * big, w: 0.12 * big, h: 0.12 * big, top: 0.2, tilt: 90, color: "#ff8a2a" }); }
        "Star" => solid_star(#{ x: x, y: y + 0.15 * big, z: z, w: 0.46 * big, h: 0.46 * big, d: 0.16 * big, color: "#ffc83d", look: "glow" }),
        "Bell" => { solid_can(#{ x: x, y: y + 0.12 * big, z: z, w: 0.36 * big, h: 0.3 * big, top: 0.45, round: 0.04, color: "#ffc02e" }); solid_ball(#{ x: x, y: y + 0.31 * big, z: z, size: 0.12 * big, color: "#ff6f8f" }); }
        "Lantern" => { solid_can(#{ x: x, y: y + 0.14 * big, z: z, w: 0.26 * big, h: 0.28 * big, round: 0.05, color: "#fff0a0", look: "glow" }); for s in [0.0, 0.29] { solid_can(#{ x: x, y: y + s * big, z: z, w: 0.31 * big, h: 0.06 * big, round: 0.02, color: "#e2574c" }); } }
        "Crown" => { solid_can(#{ x: x, y: y + 0.09 * big, z: z, w: 0.36 * big, h: 0.2 * big, top: 1.15, color: "#ffc02e" }); for i in 0..5 { let a = i * 1.2566; solid_ball(#{ x: x + sin(a) * 0.19 * big, y: y + 0.26 * big, z: z + cos(a) * 0.19 * big, size: 0.11 * big, color: "#ff5f8f" }); } }
        _ => { solid_ball(#{ x: x, y: y + 0.02 * big, z: z, size: 0.3 * big, color: "#ff4f45" }); solid_ball(#{ x: x, y: y + 0.09 * big, z: z, w: 0.25 * big, h: 0.22 * big, d: 0.25 * big, color: "#ffffff" }); solid_can(#{ x: x, y: y + 0.26 * big, z: z, w: 0.05 * big, h: 0.18 * big, color: "#ff4f45" }); }
    }
}
fn draw_line(w) {
    let l = this.line; let to = this.tip();
    if l == () {
        // Where the float would land: a ring, dashed so it shows on any water
        if this.aiming || this.keys { let r = 0.42 + wave(3.0, 0) * 0.04; for i in 0..10 { let a = i * 0.6283; solid_block(#{ x: this.mark[0] + sin(a) * r, y: 0.05, z: this.mark[1] + cos(a) * r, w: 0.17, h: 0.04, d: 0.07, round: 0.02, turn: a * 57.29578, color: "#ffffff", look: "glow" }); } }
        this.draw_float(to[0], to[1] - 0.55, to[2], 0.9); stick(to, [to[0], to[1] - 0.3, to[2]], 0.018, "#ffffff");
        return;
    }
    let x = l.x; let y = 0.0; let z = l.z;
    if l.does == "fly" { let part = min(l.t / 0.6, 1.0); x = to[0] + (l.x - to[0]) * part; z = to[2] + (l.z - to[2]) * part; y = to[1] * (1.0 - part) + sin(part * 3.1416) * 1.9; }
    else if l.does == "wait" { y = wave(2.0, 0) * 0.03; }
    else if l.does == "nibble" { y = -0.13 * max(1.0 - l.t * 4.0, 0.0) + wave(2.0, 0) * 0.02; }
    else if l.does == "bite" { y = -0.42; }
    if l.does == "reel" {
        let s = this.shadows[l.who]; let f = fish_of(s.id);
        let shakes = if l.warn { sin(this.time * 50.0) * 0.05 } else { 0.0 };
        solid_goo(#{ name: "held", x: x + shakes, y: -0.28 + if l.tug { wave(9.0, 0) * 0.08 } else { 0.0 }, z: z, size: s.size * 1.1, foot: 0, color: f.color, marks: f.marks, mark: f.mark, mood: if l.tug { "joy" } else { "happy" }, turn: s.turn * 0.5, wears: goo_wears(f) });
        this.draw_float(x + shakes, s.size * 0.75, z + s.size * 0.4, 0.75);
        y = s.size * 0.9;
    } else { this.draw_float(x, y, z, 1.0); }
    let color = if l.does == "reel" { mix("#ffffff", "#ff3a2a", limit(l.tight * 1.2, 0.0, 1.0)) } else { "#ffffff" };
    // The line hangs a little while it's loose
    let low = if l.does == "reel" { (1.0 - l.tight) * 0.3 } else { 0.45 }; let last = to;
    for i in 1..7 { let part = i / 6.0; let p = [to[0] + (x - to[0]) * part, max(to[1] + (y + 0.2 - to[1]) * part - sin(part * 3.1416) * low, y + 0.1), to[2] + (z - to[2]) * part]; stick(last, p, if l.does == "reel" { 0.035 } else { 0.02 }, color); last = p; }
}
fn goo_wears(f) { let all = #{ fish_tail: f.color }; if f.wears != () { for w in f.wears { all[w] = ""; } } all }

/* ---- Words over the water ---- */

fn season_sign(n) { ["flower", "sun", "leaf", "cloud"][n] }
fn season_color(n) { ["#ff8fc0", "#ffb52e", "#f0803a", "#9fd0f5"][n] }
fn hour_sign(n) { ["cloud", "sun", "sun", "moon"][n] }
fn draw_words(w) {
    let h = view_height();
    rect(0.18, 0.03, 0.64, 0.12, 0.05, "shade");
    text(w.name, 0.5, 0.072, fits(w.name, 0.4, 0.05), "light");
    let when = season_name(this.season) + " " + hour_name(this.hour);
    sign(season_sign(this.season), 0.27, 0.098, 0.036, 0.036, season_color(this.season)); text(when, 0.52, 0.118, fits(when, 0.42, 0.036), "#d8e4ff");
    if this.wish != () && this.line == () {
        let words = wish_words(this.wish); let who = content("people")[this.wish.who];
        rect(0.18, 0.165, 0.64, 0.085, 0.04, "light"); goo(#{ name: "wisher", x: 0.155, y: 0.15, size: 0.11, color: who.color, mood: who.mood ?? "happy", eyes: who.eyes ?? "round" });
        text(words + if this.wish.n > 1 && this.wish.kind != "long" { " (" + this.wish.got + ")" } else { "" }, 0.54, 0.209, fits(words, 0.46, 0.036), "ink");
    }
    for b in this.spots() {
        switch b.id {
            "map" => draw_map_button(b),
            "book" => { rect(b.x, b.y, b.w, b.h, 0.035, "#ff7a5c"); rect(b.x + 0.024, b.y + 0.018, 0.075, 0.084, 0.012, "light"); sign("heart", b.x + 0.041, b.y + 0.038, 0.042, 0.042, "#ff7a5c"); }
            "nap" => { rect(b.x, b.y, b.w, b.h, 0.05, "#5a55c0"); sign(hour_sign((this.hour + 1) % 4), b.x + 0.025, b.y + 0.035, 0.06, 0.06, "#ffe27a"); text("Nap", b.x + 0.175, b.y + 0.067, 0.05, "light"); }
            _ => {}
        }
    }
    let l = this.line;
    if this.note_time > 0.0 { hint(this.note, 0.31); }
    if l == () { if this.casts < 3 && !this.talking() { hint(if this.keys { "Arrows aim, Space casts" } else { "Press near a shadow" }, h - 0.3); } return; }
    if l.does == "bite" { let g = 1.0 + wave(8.0, 0) * 0.06; let at = on_screen(l.x, 0.9, l.z); if at != () { rect(at.x - 0.05 * g, at.y - 0.13 * g, 0.1 * g, 0.13 * g, 0.04, "#ff4f45"); text("!", at.x, at.y - 0.062 * g, 0.11 * g, "light"); } hint("Press!", h - 0.3); }
    else if l.does == "nibble" && this.visits < 4 { hint("Wait for it...", h - 0.3); }
    else if l.does == "reel" {
        let red = l.tight > 0.65;
        rect(0.14, h - 0.19, 0.72, 0.13, 0.05, "shade");
        rect(0.18, h - 0.105, 0.64, 0.028, 0.014, "#ffffff33"); if l.tight > 0.03 { rect(0.18, h - 0.105, 0.64 * min(l.tight, 1.0), 0.028, 0.014, if red { "bad" } else { "#7fe08a" }); }
        text(if l.tug || l.warn { "Let go!" } else if this.holds() { "Reeling in" } else { "Hold to reel" }, 0.5, h - 0.142, 0.05, if l.tug || l.warn { "#ffd84a" } else { "light" });
    }
}

/* ---- The picture ---- */

fn draw_photo() {
    let p = this.photo; let f = fish_of(p.id); let h = view_height(); let up = min(p.t / 0.5, 1.0); let hop = sin(up * 3.1416) * 0.5;
    let look = #{ name: "star", x: 0, y: 3.15 + hop + wave(1.6, 0) * 0.05, z: 4.2, size: 1.7 + min(p.long, 70) * 0.008, foot: 0, color: f.color, marks: f.marks, mark: f.mark, mood: "joy", turn: wave(0.9, 0) * 14.0, wears: goo_wears(f) };
    solid_goo(look);
    if p.t < 0.25 { plain_rect(-1.6, -0.6, 4.2, h + 1.2, fade("#ffffff", 1.0 - p.t * 4.0)); }
    let y = h - 0.73;
    if p.fresh { let g = grow("new" + this.visits); rect(0.5 - 0.17 * g, 0.12, 0.34 * g, 0.1 * g, 0.045, "#ff4f8f"); text("New!", 0.5, 0.12 + 0.052 * g, 0.066 * g, "light"); }
    if p.opens != "" { hint(p.opens, 0.31); }
    rect(0.07, y, 0.86, 0.49, 0.06, "shade"); rect(0.085, y + 0.015, 0.83, 0.46, 0.05, "light");
    text(f.name, 0.5, y + 0.075, fits(f.name, 0.7, 0.075), "ink");
    text(p.long + " cm", 0.5, y + 0.142, 0.045, "#6a6488");
    let names = ["Met", "Big", "Calm"]; let got = [true, this.book[p.id].big, this.book[p.id].calm];
    for i in 0..3 { let x = 0.27 + i * 0.23; let g = 0.1 * if got[i] { grow("ps" + this.visits + i) } else { 1.0 }; sign("star", x - g / 2.0, y + 0.225 - g / 2.0, g, g, if got[i] { "star" } else { "#d4d0e0" }); text(names[i], x, y + 0.297, 0.035, "#6a6488"); }
    text_box(if p.wish != "" { content("people")[p.wisher].who + ": " + p.wish } else { f.says }, 0.13, y + 0.33, 0.74, 0.125, 0.043, if p.wish != "" { "good" } else { "ink" });
    let b = this.spots()[0]; draw_button(b, "Let go");
}

/* ---- The map and the book ---- */

fn draw_waters() {
    let h = view_height();
    // The water you were at last, behind them all
    let here = waters()[this.water]; look_here(); this.draw_air(here); this.draw_land(here); this.draw_water(here);
    plain_rect(-1.6, -0.6, 4.2, h + 1.2, "#0d1f3f4a");
    let g = ["#7fd06a", "#f0a860", "#cfe8f8", "#8a6cc0", "#ffe2a0"];
    rect(0.14, 0.035, 0.72, 0.13, 0.05, "shade"); text("Goo Fishing", 0.5, 0.082, 0.062, "light"); text(this.met() + " of 40 met, " + counted(this.stars_all(), "star"), 0.5, 0.135, 0.036, "#d8e4ff");
    for s in this.water_spots() {
        let i = parse_int(s.id.sub_string(5)); let w = waters()[i]; let open = this.is_open(i);
        rect(s.x, s.y + 0.012, s.w, s.h, 0.06, mix(if open { g[i] } else { "#2c3a63" }, "#101a3c", 0.45)); rect(s.x, s.y, s.w, s.h, 0.06, if open { g[i] } else { "#33446f" });
        rect(s.x + 0.02, s.y + 0.017, 0.28, s.h - 0.034, 0.062, if open { mix(g[i], "#ffffff", 0.55) } else { "#46598a" });
        pool(s.x + 0.029, s.y + 0.026, 0.262, s.h - 0.052, 0.055, if open { w.water } else { mix(w.water, "#33446f", 0.55) });
        if open { let f = (); for one in all_fish() { if one.waters[0] == i && this.book[one.id] != () { f = one; } } if f != () { goo(#{ name: "on" + i, x: s.x + 0.1, y: s.y + 0.035 + wave(1.2, i) * 0.006, size: 0.12, color: f.color, marks: f.marks, mark: f.mark, foot: 0 }); } else { draw_flat_fish(s.x + 0.16, s.y + s.h / 2.0, 0.13, mix(w.water, "#000020", 0.45)); } }
        else { rect(s.x + 0.125, s.y + 0.09, 0.075, 0.06, 0.015, "#e8e9f2"); frame(s.x + 0.138, s.y + 0.052, 0.049, 0.065, 0.024, 0.012, "#e8e9f2"); }
        let ink = if i == 3 || !open { "light" } else { "ink" };
        text_left(w.name, s.x + 0.33, s.y + 0.066, 0.056, ink);
        text_left(if open { w.says } else { "Meet " + counted(w.opens, "goo") + " to open" }, s.x + 0.33, s.y + 0.113, 0.036, ink);
        if open { for k in 0..this.all_in(i) { plain_oval(s.x + 0.33 + k * 0.042, s.y + 0.143, 0.028, 0.028, if k < this.met_in(i) { "#ff5f8f" } else { fade("#2b2340", 0.22) }); } }
    }
    let b = spot_named(this.spots(), "book"); if b != () { draw_button(b, if demo() { "The Book" } else { "Your Book" }, "#ff7a5c", true); }
}
fn draw_flat_fish(x, y, size, color) { oval(x - size * 0.42, y - size * 0.26, size * 0.72, size * 0.52, color); sign("heart", x + size * 0.12, y - size * 0.23, size * 0.46, size * 0.46, color, 90); }

fn draw_book() {
    let h = view_height(); sky("#ffb08a", "#ffe6c8");
    rect(0.02, 0.17, 0.96, h - 0.345, 0.05, "#ff7a5c"); rect(0.032, 0.18, 0.936, h - 0.365, 0.04, "page");
    let title = if this.page < 5 { waters()[this.page].name } else { "Floats and Hats" };
    rect(0.18, 0.035, 0.64, 0.12, 0.05, "shade"); text(title, 0.5, 0.082, fits(title, 0.56, 0.058), "light"); text(if this.page < 5 { this.met_in(this.page) + " of " + this.all_in(this.page) + " met" } else { this.wishes + " wishes granted" }, 0.5, 0.13, 0.035, "#d8e4ff");
    if this.page == 5 {
        text("Floats", 0.5, 0.232, 0.045, "ink"); text("Hats, one for every 2 wishes", 0.5, 0.795, 0.042, "ink");
        let floats = content("floats");
        for i in 0..6 { let x = 0.05 + (i % 3) * 0.305; let y = 0.27 + (i / 3) * 0.23; let open = i < this.floats_open(); rect(x, y, 0.29, 0.21, 0.04, if this.float == i { "#ffd84a" } else if open { "light" } else { "#d6d9e6" }); this.draw_flat_float(i, x + 0.145, y + 0.078, open); text(if open { floats[i].name } else { "Meet " + floats[i].opens }, x + 0.145, y + 0.148, 0.038, "ink"); if open { text(floats[i].says, x + 0.145, y + 0.183, fits(floats[i].says, 0.27, 0.03), "#6a6488"); } }
        let hats = content("hats");
        for i in 0..hats.len() { let x = 0.05 + (i % 4) * 0.2275; let y = 0.86 + (i / 4) * 0.2; let open = i < this.hats_open(); rect(x, y, 0.215, 0.185, 0.04, if this.hat == i { "#ffd84a" } else if open { "light" } else { "#d6d9e6" }); if i == 0 { goo(#{ name: "bare", x: x + 0.05, y: y + 0.035, size: 0.115, color: "hero" }); } else if open { worn_picture(hats[i], x + 0.04, y + 0.025, 0.135, ""); } else { text("?", x + 0.1075, y + 0.095, 0.08, "off"); } }
    } else {
        let list = this.page_fish();
        for i in 0..list.len() {
            let f = list[i]; let x = 0.05 + (i % 2) * 0.46; let y = 0.19 + (i / 2) * 0.255; let b = this.book[f.id];
            if this.looking == f.id { rect(x, y, 0.44, 0.24, 0.04, "#ffd84a"); rect(x + 0.01, y + 0.01, 0.42, 0.22, 0.032, "light"); text_box(if b == () { this.when_words(f) } else { f.says + " " + this.when_words(f) }, x + 0.025, y + 0.02, 0.39, 0.2, 0.036, "ink"); continue; }
            rect(x, y, 0.44, 0.24, 0.04, if b == () { "#dce3f2" } else { "light" });
            if b == () { draw_flat_fish(x + 0.1, y + 0.095, 0.15, "#a9b4cf"); text_left("?", x + 0.2, y + 0.062, 0.06, "#8b94b4"); }
            else {
                goo(#{ name: "book " + f.id, x: x + 0.025, y: y + 0.025, size: 0.145, color: f.color, marks: f.marks, mark: f.mark, foot: 0, loose: 0.4 });
                text_left(f.name, x + 0.19, y + 0.05, fits(f.name, 0.23, 0.044), "ink"); text_left(b.best + " cm", x + 0.19, y + 0.088, 0.032, "#6a6488");
            }
            let got = [b != (), b != () && b.big, b != () && b.calm];
            for k in 0..3 { sign("star", x + 0.19 + k * 0.05, y + 0.11, 0.044, 0.044, if got[k] { "star" } else { "#c3cadd" }); }
            // When they're about: the seasons, then the hours
            for k in 0..4 { let on = f.seasons.contains(k); sign(season_sign(k), x + 0.02 + k * 0.05, y + 0.18, 0.038, 0.038, if on { season_color(k) } else { "#cdd3e2" }); }
            for k in 0..4 { let on = f.hours.contains(k); text(["M", "D", "E", "N"][k], x + 0.255 + k * 0.045, y + 0.2, 0.038, if on { "#4a4690" } else { "#cdd3e2" }); }
        }
    }
    for b in this.spots() { switch b.id { "before" | "after" => { rect(b.x, b.y, b.w, b.h, 0.045, "shade"); sign("arrow", b.x + 0.032, b.y + 0.032, 0.066, 0.066, "light", if b.id == "before" { 180 } else { 0 }); } "close" => draw_button(b, "Close"), _ => {} } }
}
fn draw_flat_float(i, x, y, open) {
    if !open { text("?", x, y, 0.08, "off"); return; }
    switch i {
        0 => { oval(x - 0.04, y - 0.03, 0.08, 0.08, "#ff4f45"); oval(x - 0.032, y - 0.034, 0.064, 0.042, "#ffffff"); }
        1 => { oval(x - 0.05, y - 0.012, 0.1, 0.06, "#ffd83a"); oval(x - 0.005, y - 0.05, 0.055, 0.055, "#ffd83a"); sign("drop", x + 0.04, y - 0.036, 0.026, 0.03, "#ff8a2a", 90); }
        2 => { sign("drop", x - 0.042, y - 0.05, 0.084, 0.09, "#ffc02e"); oval(x - 0.014, y + 0.03, 0.028, 0.028, "#ff6f8f"); }
        3 => sign("star", x - 0.05, y - 0.052, 0.1, 0.1, "#ffc83d"),
        4 => { rect(x - 0.03, y - 0.045, 0.06, 0.09, 0.02, "#fff0a0"); rect(x - 0.036, y - 0.055, 0.072, 0.02, 0.008, "#e2574c"); rect(x - 0.036, y + 0.035, 0.072, 0.02, 0.008, "#e2574c"); }
        _ => sign("crown", x - 0.05, y - 0.05, 0.1, 0.1, "#ffc02e")
    }
}
