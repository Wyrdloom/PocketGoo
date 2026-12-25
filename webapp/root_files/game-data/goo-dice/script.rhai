// Goo Dice. Side 1 is you, and side 2 the computer or a friend. `rolls` is how many of a turn's three rolls are used.
// A die has its number (`v`) and whether it's kept, and `physics` slides it over the tray as seen from above (`x`, `y`).
// Its number is picked by chance as it's thrown, after everybody chose. The tumbling only leads up to it.
fn lines() { ["Ones", "Twos", "Threes", "Fours", "Fives", "Sixes", "Three alike", "Four alike", "Three and two", "Four in a row", "Five in a row", "All alike", "Anything"] }
fn die_size() { 0.62 }
fn toss_time() { 1.25 }

fn start(puzzle) {
    let dice = [];
    for i in 0..5 { dice.push(#{ x: -1.44 + i * 0.72, y: 0.0, angle: (i * 37 % 50 - 25) * 1.0, v: i + 1, kept: false, thrown: false, spin: 0.0, vx: 0.0, vy: 0.0, turns: 1 }); }
    #{ turn: 1, rolls: 0, dice: dice, sheets: [blank(), blank()], toss: 0.0, hops: 0, wait: 0.8, plan: (), five: [], says: "", mood: "happy", mood_time: 0.0, mood_of: 1, over: false }
}
fn blank() { let all = []; for i in 0..13 { all.push(-1); } all }
// A demo is the Hard game, with the computer at both ends
fn sides() { if demo() { 2 } else { level().sides } }
fn skill() { if demo() { 3 } else { level().skill } }
fn computers() { demo() || this.turn == 2 && skill() > 0 }
fn who(side) { if demo() { if side == 1 { "Red" } else { "Blue" } } else if sides() == 1 || skill() > 0 { if side == 1 { "You" } else { "The computer" } } else if side == 1 { "Red" } else { "Blue" } }
fn side_color(side) { if side == 1 { "red" } else { "blue" } }

/* ---- Counting ---- */
fn counts(values) { let n = [0, 0, 0, 0, 0, 0]; for v in values { n[v - 1] += 1; } n }
// What five dice are worth on each line
fn worth(n) {
    let sum = 0; let most = 0; let pair = false; let run = 0; let long = 0; let all = [];
    for i in 0..6 {
        let c = n[i];
        all.push(c * (i + 1));
        sum += c * (i + 1);
        if c > most { most = c; }
        if c == 2 { pair = true; }
        if c > 0 { run += 1; if run > long { long = run; } } else { run = 0; }
    }
    all.push(if most >= 3 { sum } else { 0 });
    all.push(if most >= 4 { sum } else { 0 });
    all.push(if most == 5 || (most == 3 && pair) { 25 } else { 0 });
    all.push(if long >= 4 { 30 } else { 0 });
    all.push(if long == 5 { 40 } else { 0 });
    all.push(if most == 5 { 50 } else { 0 });
    all.push(sum);
    all
}
fn on_table() { worth(counts(this.dice.map(|d| d.v))) }
fn numbers(sheet) { let sum = 0; for i in 0..6 { sum += max(sheet[i], 0); } sum }
fn total(sheet) { let sum = 0; for p in sheet { sum += max(p, 0); } sum + if numbers(sheet) >= 63 { 35 } else { 0 } }
fn is_full(sheet) { !sheet.contains(-1) }

/* ---- Rolling ---- */
fn can_roll() { !this.over && this.toss <= 0.0 && this.rolls < 3 && (this.rolls == 0 || this.dice.some(|d| !d.kept)) }
fn throw_dice() {
    if this.rolls == 0 { for i in 0..5 { this.dice[i].kept = false; } }
    // Yours fly in from the front, and the other side's from the back
    let from = if this.turn == 2 { -1.0 } else { 1.0 };
    let place = shuffled([0, 1, 2, 3, 4]);
    for i in 0..5 {
        let d = this.dice[i];
        d.thrown = !d.kept;
        if d.thrown {
            d.v = random(6) + 1;
            d.x = (place[i] - 2) * 0.78;
            d.y = from * (0.75 + random() * 0.2);
            d.vx = -d.x * 1.2 + (random() - 0.5) * 3.0;
            d.vy = -from * (3.5 + random() * 6.5);
            d.angle = (random() - 0.5) * 50.0;
            d.spin = (random() - 0.5) * 420.0;
            d.turns = 2 + random(2);
        }
        this.dice[i] = d;
    }
    this.rolls += 1; this.toss = toss_time(); this.hops = 0; this.says = "";
    sound("throw");
}
fn slide(seconds) {
    let things = [#{ x: 0, y: -1.6, w: 6, h: 0.8, fixed: true }, #{ x: 0, y: 1.6, w: 6, h: 0.8, fixed: true }, #{ x: -2.55, y: 0, w: 0.8, h: 4, fixed: true }, #{ x: 2.55, y: 0, w: 0.8, h: 4, fixed: true }];
    let which = [];
    // (The tray is a little hollow, so they come back from its sides)
    let left = max(this.toss, 0.0) / toss_time();
    let slow = 1.0 - min(seconds * (1.9 + 11.0 * (1.0 - left) * (1.0 - left)), 0.9);
    let back = seconds * left;
    for i in 0..5 {
        let d = this.dice[i];
        if d.thrown && !d.kept { which.push(i); things.push(#{ x: d.x, y: d.y, w: die_size() * 1.1, h: die_size() * 1.1, angle: d.angle, vx: d.vx * slow - d.x * back * 1.5, vy: d.vy * slow - d.y * back * 6.0, spin: d.spin * slow, bounce: 0.75, grip: 0.3 }); }
    }
    things = physics(things, 0, seconds);
    let hit = 0.0;
    for k in 0..which.len() {
        let t = things[k + 4];
        let d = this.dice[which[k]];
        d.x = t.x; d.y = t.y; d.angle = t.angle; d.vx = t.vx; d.vy = t.vy; d.spin = t.spin;
        this.dice[which[k]] = d;
        hit = max(hit, t.hit);
    }
    hit
}
fn on_frame(seconds) {
    if demo() {
        if this.demo_on != true { this.demo_new(); }
        if this.over {
            this.demo_wait -= seconds;
            if this.demo_wait <= 0.0 { this.demo_new(); }
            this.mood_time -= seconds;
            return true;
        }
    }
    if this.mood_time > 0.0 { this.mood_time -= seconds; if this.mood_time <= 0.0 { this.mood = "happy"; } }
    if this.over { return this.mood_time > 0.0; }
    if this.toss > 0.0 {
        let hit = this.slide(seconds);
        this.toss -= seconds;
        // (They bounce three times, each lower than the last)
        let hop = (hops_at(this.toss)).to_int();
        if hop > this.hops || hit > 1.6 { sound("clack"); }
        this.hops = max(hop, this.hops);
        if this.toss <= 0.0 { this.toss = 0.0; this.landed(); }
        return true;
    }
    if !this.computers() { return this.mood_time > 0.0; }
    this.wait -= seconds;
    if this.rolls == 0 { if this.wait <= 0.0 { this.throw_dice(); } return true; }
    if this.plan == () { this.plan = #{ step: 0 }; }
    if !this.plan.contains("line") && !this.plan.contains("keep") { this.think(); return true; }
    if demo() { this.demo_acts(); return true; }
    if this.wait > 0.0 { return true; }
    if this.plan.contains("line") { this.take(this.plan.line); return true; }
    if this.plan.contains("shown") { this.plan = (); this.throw_dice(); return true; }
    for i in 0..5 { this.dice[i].kept = this.plan.keep.contains(i); }
    this.plan.shown = true; this.wait = 0.75; sound("keep");
    true
}
fn landed() {
    this.wait = 0.55; this.plan = ();
    let now = this.on_table();
    let sheet = this.sheets[this.turn - 1];
    let good = "";
    for i in [8, 9, 10, 11] { if sheet[i] < 0 && now[i] > 0 { good = lines()[i] + "!"; } }
    if good != "" { this.says = good; this.mood = "joy"; this.mood_time = 1.6; this.mood_of = this.turn; sound("good"); }
}
// 0 to 3 as the dice bounce, from how long they still tumble
fn hops_at(left) { let p = 1.0 - max(left, 0.0) / toss_time(); 3.0 * (1.0 - (1.0 - p) ** 1.6) }

/* ---- Playing ---- */
fn keep_die(i) {
    if this.computers() || this.toss > 0.0 || this.rolls == 0 || this.rolls == 3 || this.over { return false; }
    this.dice[i].kept = !this.dice[i].kept;
    sound(if this.dice[i].kept { "keep" } else { "back" });
    true
}
fn take(line) {
    let side = this.turn - 1;
    let points = this.on_table()[line];
    let before = numbers(this.sheets[side]);
    this.sheets[side][line] = points;
    let y = row_y(line) + 0.02;
    rise("+" + points, cell_x(line, this.turn) + 0.05, y, 0.06, "gold");
    let bonus = before < 63 && numbers(this.sheets[side]) >= 63;
    if bonus { rise("+35", 0.24, row_y(6), 0.08, "gold"); fireworks(["gold", side_color(this.turn)], 0.4); }
    if points >= 25 || bonus { this.mood = "joy"; sound("great"); burst(cell_x(line, this.turn) + 0.05, y, side_color(this.turn), 14); } else if points == 0 { this.mood = "worried"; sound("oh"); } else { sound("score"); }
    this.mood_time = 1.4; this.mood_of = this.turn;
    this.says = if points == 0 { "Nothing there. Never mind!" } else { "" };
    this.plan = (); this.five = []; this.rolls = 0; this.wait = 1.0;
    for i in 0..5 { this.dice[i].kept = false; this.dice[i].thrown = false; this.dice[i].x = (i - 2) * 0.76; this.dice[i].y = 0.0; }
    if sides() == 2 { this.turn = 3 - this.turn; }
    this.over = is_full(this.sheets[0]) && (sides() == 1 || is_full(this.sheets[1]));
    if this.over && demo() { this.demo_wait = 5.0; }
    if this.over { this.says = ""; sound("won"); }
}

/* ---- The demo ---- */
// It does what the computer chose as a player would: the line lights up before the points go on it, and dice are kept one
// at a time before the Roll button lights and they're thrown again. A new game follows each one.
fn demo_new() {
    let fresh = start(());
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.demo_on = true; this.demo_wait = 0.0; this.wait = 1.2;
}
fn demo_acts() {
    if this.wait > 0.0 { return; }
    if this.plan.contains("line") {
        if !this.plan.contains("shown") { this.plan.shown = true; this.wait = 1.1; sound("keep"); return; }
        this.take(this.plan.line);
        return;
    }
    for i in 0..5 {
        if this.dice[i].kept != this.plan.keep.contains(i) {
            this.dice[i].kept = !this.dice[i].kept;
            this.wait = 0.4; sound(if this.dice[i].kept { "keep" } else { "back" });
            return;
        }
    }
    if !this.plan.contains("shown") { this.plan.shown = true; this.wait = 0.7; return; }
    this.plan = ();
    this.throw_dice();
}

/* ---- The computer ---- */
// It only knows what anybody can count. For each handful of dice, `next` tells which one it becomes with a 1 to 6 added, so
// what a handful is worth is the average of those six, from five dice down to none.
fn think() {
    let step = this.plan.step;
    let sheet = this.sheets[this.turn - 1];
    let skill = skill();
    // (Easy stops after two rolls)
    let last = this.rolls == 3 || (skill == 1 && this.rolls == 2);
    if skill == 1 || last {
        let now = this.on_table();
        let best = -1; let most = -1000.0;
        for i in 0..13 { if sheet[i] < 0 { let w = value(i, now[i], skill); if w > most { most = w; best = i; } } }
        if last || now[best] >= 25 { this.plan.line = best; return; }
        // Easy keeps what it has the most of, and never sees a row coming
        let n = counts(this.dice.map(|d| d.v));
        let face = 0;
        for i in 0..6 { if n[i] >= n[face] { face = i; } }
        this.plan.keep = [];
        for i in 0..5 { if this.dice[i].v == face + 1 { this.plan.keep.push(i); } }
        return;
    }
    // What each roll of five would bring stays the same for the whole turn
    if this.five.len() < 252 {
        let hands = content("hands");
        let from = this.five.len();
        for k in from..from + 42 {
            let now = worth(counts(hands[k]));
            let most = -1000.0;
            for i in 0..13 { if sheet[i] < 0 { let w = value(i, now[i], skill); if w > most { most = w; } } }
            this.five.push(most);
        }
    } else {
        let again = step == 1;
        let next = content("next");
        this.plan.all = averages(if again { best_kept(this.plan.all, next) } else { this.five }, next);
        // Medium looks one roll ahead, and Hard as many as there are
        if again || this.rolls == 2 || skill == 2 { this.choose(next); return; }
        this.plan.step = 1;
    }
}
// What points on a line are worth to it. Hard also counts what the line would bring later, and the bonus
fn value(line, points, skill) {
    if skill < 3 { return points * 1.0; }
    let p = points - setting("usual")[line];
    if line < 6 { p += (points - 3 * (line + 1)) * 0.3; }
    p
}
// Handfuls are numbered from none (0), and one die (1 to 6), up to five (210 to 461)
fn averages(five, next) {
    let all = [];
    all.pad(210, 0.0);
    all += five;
    for i in 0..210 { let k = 209 - i; let sum = 0.0; for to in next[k] { sum += all[to]; } all[k] = sum / 6.0; }
    all
}
// For each roll of five, the most that keeping any of its dice is worth
fn best_kept(all, next) {
    for k in 0..210 { let w = all[k]; for to in next[k] { if w > all[to] { all[to] = w; } } }
    all.extract(210, 252)
}
fn choose(next) {
    let all = this.plan.all;
    let most = -1000.0; let keep = [];
    for mask in 0..32 {
        let at = 0; let these = [];
        for i in 0..5 { if (mask >> i) % 2 == 1 { these.push(i); } }
        for i in these { at = next[at][this.dice[i].v - 1]; }
        if all[at] > most + 0.000001 || (these.len() == 5 && all[at] > most - 0.000001) { most = all[at]; keep = these; }
    }
    if keep.len() == 5 { this.rolls = 3; this.plan = #{ step: 0 }; } else { this.plan = #{ step: 0, keep: keep }; }
}

/* ---- What can be pressed ---- */
fn row_y(line) { 0.905 + (if line < 6 { line } else { line - 6 }) * 0.095 }
fn cell_x(line, side) { (if line < 6 { 0.03 } else { 0.51 }) + if sides() == 1 { 0.325 } else { 0.262 + (side - 1) * 0.098 } }
fn can_take(line) { !this.over && !this.computers() && this.toss <= 0.0 && this.rolls > 0 && this.sheets[this.turn - 1][line] < 0 }
fn roll_button() { #{ id: "roll", x: 0.5, y: 0.785, w: 0.47, h: 0.105, label: if this.rolls == 0 { "Roll the dice" } else { "Roll again, " + (3 - this.rolls) + " left" }, key: "r" } }
// On a phone held sideways: the sheet, and beside it the points over the tray (part 2, where only the scene shows)
fn sideways() { [[0.0, 0.765, 1.0, 0.835], [0.02, 0.02, 0.96, 0.12], [0.0, 9.0, 1.0, 0.98]] }
fn spots() {
    let all = [];
    if this.over || this.computers() || this.toss > 0.0 { return all; }
    if this.rolls > 0 && this.rolls < 3 {
        look();
        for i in 0..5 {
            let p = this.die_place(i);
            let at = on_screen(p[0], die_size() / 2.0, p[1]);
            if at != () { all.push(#{ id: "die" + (i + 1), x: at.x - 0.07, y: at.y - 0.075, w: 0.14, h: 0.14, label: this.dice[i].v + if this.dice[i].kept { ", kept" } else { "" } }); }
        }
    }
    if this.can_roll() { all.push(this.roll_button()); }
    let now = this.on_table();
    for i in 0..13 { if this.can_take(i) { all.push(#{ id: "line" + i, x: if i < 6 { 0.03 } else { 0.51 }, y: row_y(i), w: 0.46, h: 0.088, label: lines()[i] + ", " + counted(now[i], "point") }); } }
    all
}
fn on_spot(id) {
    if id == "roll" { if !this.can_roll() || this.computers() { return false; } this.throw_dice(); return true; }
    if id.starts_with("die") { return this.keep_die(parse_int(id.sub_string(3)) - 1); }
    let line = parse_int(id.sub_string(4));
    if !this.can_take(line) { return false; }
    this.take(line);
    true
}
fn on_key(key) {
    if key.len() == 1 && "12345".contains(key) { return this.keep_die(parse_int(key) - 1); }
    false
}

/* ---- Telling ---- */
fn lead() { total(this.sheets[0]) - total(this.sheets[1]) }
fn score() { total(this.sheets[0]) }
fn finished() {
    if demo() || !this.over { return false; }
    let mine = total(this.sheets[0]);
    if sides() == 1 { return #{ won: true, text: counted(mine, "point") + ". " + if mine >= 250 { "Wonderful rolling!" } else if mine >= 200 { "Well rolled!" } else { "A fine game!" } }; }
    let other = total(this.sheets[1]);
    if mine == other { return #{ won: true, text: "A draw, " + mine + " all." }; }
    let first = mine > other;
    #{ won: first || level().skill == 0, text: who(if first { 1 } else { 2 }) + (if first && level().skill > 0 { " win, " } else { " wins, " }) + max(mine, other) + " to " + min(mine, other) + "." }
}
fn told() {
    if this.over { return "The sheet is full"; }
    if this.says != "" { return this.says; }
    if this.toss > 0.0 { return "Rolling…"; }
    if demo() { return who(this.turn) + if this.rolls == 0 { "'s turn" } else if this.plan != () && this.plan.contains("line") { " takes " + lines()[this.plan.line] } else { " is thinking" }; }
    if this.computers() { return if this.rolls == 0 { "The computer's turn" } else { "The computer is thinking" }; }
    if this.rolls == 0 { return if sides() == 2 && level().skill == 0 { who(this.turn) + "'s turn" } else { "Your turn" }; }
    if this.rolls == 3 { return "Pick a line for your dice"; }
    "Tap dice to keep, or pick a line"
}
fn status() {
    if this.over { return ""; }
    let words = this.told();
    words += if "!?…".contains(words.sub_string(-1)) { " " } else { ". " };
    if this.toss <= 0.0 && this.rolls > 0 { for d in this.dice { words += d.v + " "; } }
    words + who(1) + " " + total(this.sheets[0]) + if sides() == 2 { ", " + who(2).to_lower() + " " + total(this.sheets[1]) } else { "" }
}

/* ---- Drawing ---- */
// (The tray is larger, and in its own part, when they're side by side)
fn look() {
    let part = shown_part(2);
    if part == () { camera(0, 7.4, 6.9, 0, -1.72, 2.12, 38); return; }
    let x = (0.5 - part[0] - part[2] / 2.0) * 4.7; let up = (part[1] + part[3] / 2.0 - 0.28) * 4.2;
    camera(x, 7.4 + up * 0.464, 6.9 - up * 0.885, x, -1.72 + up * 0.464, 2.12 - up * 0.885, 29.7);
}
// Where a die is, over the tray or in its own place on the shelf in front
fn die_place(i) { let d = this.dice[i]; if d.kept { [(i - 2) * 0.8, 1.82] } else { [d.x, d.y] } }
// [tilt, roll] that puts each number on top
fn way_up(v) { [[0, 0], [-90, 0], [0, -90], [0, 90], [90, 0], [180, 0]][v - 1] }
fn die_model(name, color) {
    if !model(name) { return; }
    let s = die_size();
    let r = s / 2.0;
    solid_block(#{ w: s, h: s, d: s, round: s * 0.2, color: color });
    let a = s * 0.25;
    for v in 0..6 {
        let w = s * if v == 0 { 0.34 } else { 0.19 };
        let h = s * 0.06;
        let c = if v == 0 { "gold" } else { "light" };
        for p in pip_places(v + 1) {
            switch v {
                0 => solid_can(#{ x: p[0] * a, y: r, z: p[1] * a, w: w, h: h, round: h * 0.4, color: c }),
                5 => solid_can(#{ x: p[0] * a, y: -r, z: p[1] * a, w: w, h: h, round: h * 0.4, color: c }),
                1 => solid_can(#{ x: p[0] * a, y: p[1] * a, z: r, w: w, h: h, round: h * 0.4, tilt: 90, color: c }),
                4 => solid_can(#{ x: p[0] * a, y: p[1] * a, z: -r, w: w, h: h, round: h * 0.4, tilt: 90, color: c }),
                2 => solid_can(#{ x: r, y: p[0] * a, z: p[1] * a, w: w, h: h, round: h * 0.4, roll: 90, color: c }),
                _ => solid_can(#{ x: -r, y: p[0] * a, z: p[1] * a, w: w, h: h, round: h * 0.4, roll: 90, color: c })
            }
        }
    }
    end_model();
}
fn draw_scene() {
    look();
    sky("sky", "haze");
    sunlight(-0.45, 0.8, 0.5, 1);
    if model("glade") {
        solid_block(#{ y: -0.62, z: -6, w: 60, h: 0.5, d: 50, color: "grass", look: "grass" });
        for i in 0..26 {
            let x = (luck(i) - 0.5) * 13.0; let z = -2.4 - luck(i + 50) * 5.0;
            if i % 2 == 0 { x = (if i % 4 == 0 { -1 } else { 1 }) * (3.0 + luck(i) * 3.0); z = -2.0 + luck(i + 50) * 4.0; }
            let c = ["light", "gold", "petal"][i % 3];
            for k in 0..5 { let a = k * 1.2566; solid_ball(#{ x: x + cos(a) * 0.09, y: -0.2, z: z + sin(a) * 0.09, w: 0.12, h: 0.06, d: 0.12, color: c }); }
            solid_ball(#{ x: x, y: -0.18, z: z, w: 0.09, h: 0.09, d: 0.09, color: if c == "gold" { "light" } else { "gold" } });
            solid_can(#{ x: x, y: -0.3, z: z, w: 0.03, h: 0.2, color: "leaves" });
        }
        // Mushrooms at the back
        for i in 0..4 {
            let x = [-3.6, -3.0, 3.1, 3.8][i]; let z = [-2.4, -3.0, -2.7, -2.0, -3.3][i]; let s = [0.9, 0.6, 1.0, 0.6, 0.7][i];
            solid_can(#{ x: x, y: -0.4 + s * 0.35, z: z, w: s * 0.3, h: s * 0.7, top: 0.8, round: 0.05, color: "light" });
            solid_ball(#{ x: x, y: -0.4 + s * 0.75, z: z, w: s, h: s * 0.62, d: s, color: "petal" });
            for k in 0..5 { let a = k * 1.26 + i; solid_ball(#{ x: x + cos(a) * s * 0.3, y: -0.4 + s * 0.96, z: z + sin(a) * s * 0.3, w: s * 0.17, h: s * 0.1, d: s * 0.17, color: "light" }); }
        }
        end_model();
    }
    if model("tray") {
        // A pool of goo with a soft rim, and a shelf in front for the dice that are kept
        solid_block(#{ y: -0.2, z: 0.42, w: 5.0, h: 0.4, d: 4.0, round: 0.2, color: "rim", look: "jelly" });
        solid_block(#{ y: 0.0, w: 4.4, h: 0.06, d: 2.5, round: 0.03, color: "floor" });
        for x in [-2.33, 2.33] { solid_block(#{ x: x, y: 0.12, w: 0.3, h: 0.5, d: 2.95, round: 0.14, color: "rim", look: "jelly" }); }
        for z in [-1.33, 1.33] { solid_block(#{ y: 0.12, z: z, w: 4.95, h: 0.5, d: 0.28, round: 0.13, color: "rim", look: "jelly" }); }
        for i in 0..5 { solid_block(#{ x: (i - 2) * 0.8, y: 0.0, z: 1.82, w: 0.72, h: 0.05, d: 0.68, round: 0.02, color: "floor" }); }
        end_model();
    }
    solid_model("glade", #{});
    solid_model("tray", #{});
    for side in 1..=sides() {
        let on = side == this.turn && !this.over;
        let x = if sides() == 1 { 0.0 } else { (side * 2 - 3) * 0.78 };
        let mood = if this.over { if sides() == 1 || (side == 1) == (this.lead() >= 0) { "joy" } else { "happy" } } else if side == this.mood_of { this.mood } else { "happy" };
        let watch = this.dice[2];
        solid_goo(#{ name: "side" + side, x: x, y: -0.36 + if on { abs(wave(3.0, side)) * 0.1 } else { 0 }, z: -2.05, size: 1.15, color: side_color(side), mood: mood, eyes: if side == 2 { "slits" } else { "round" }, look_x: if this.toss > 0.0 { limit((watch.x - x) * 0.5, -1.0, 1.0) } else { 0 }, look_y: 0.6, wears: if side == 2 && skill() > 0 { ["glasses"] } else { [] } });
    }
    die_model("die 1", "red");
    die_model("die 2", "blue");
    // (Between turns the dice wait in the color of who rolls next)
    let p = 1.0 - this.toss / toss_time();
    for i in 0..5 {
        let d = this.dice[i];
        let at = this.die_place(i);
        let up = way_up(d.v);
        let m = #{ x: at[0], y: die_size() / 2.0 + 0.03, z: at[1], turn: if d.kept { 0.0 } else { -d.angle }, tilt: up[0] * 1.0, roll: up[1] };
        if this.toss > 0.0 && d.thrown && !d.kept {
            let left = (1.0 - p) ** 1.7;
            let a = d.turns * 360.0 * left;
            m.tilt += a * if this.turn == 2 { -1.0 } else { 1.0 };
            let part = hops_at(this.toss);
            let hop = abs(sin(part * PI())) * 1.7 * left;
            // (On an edge it stands higher than on a side)
            m.y = 0.03 + die_size() / 2.0 * (abs(cos(a / 57.29578)) + abs(sin(a / 57.29578))) + hop;
            glide_from("x" + i, m.x); glide_from("z" + i, m.z); glide_from("a" + i, m.turn);
        } else {
            m.x = glide("x" + i, m.x); m.z = glide("z" + i, m.z); m.turn = glide("a" + i, m.turn);
            m.y += min(abs(m.x - at[0]) + abs(m.z - at[1]), 1.0) * 0.7;
        }
        solid_model("die " + this.turn, m);
    }
}
fn PI() { 3.14159265 }
fn draw_face(v, x, y, s, color) {
    rect(x, y, s, s, s * 0.22, color);
    let r = s * if v == 1 { 0.3 } else { 0.19 };
    for p in pip_places(v) { plain_oval(x + s / 2.0 - r / 2.0 + p[0] * s * 0.25, y + s / 2.0 - r / 2.0 + p[1] * s * 0.25, r, r, if v == 1 { "gold" } else { "light" }); }
}
fn draw() {
    this.draw_scene();
    // The scores
    for side in 1..=sides() {
        let x = if side == 1 { 0.03 } else { 0.69 };
        let on = side == this.turn && !this.over && sides() == 2;
        rect(x, 0.03, 0.28, 0.1, 0.05, if on { side_color(side) } else { "deep" });
        let name = if sides() == 1 { "Points" } else if side == 2 && skill() > 0 && !demo() { "Computer" } else { who(side) };
        text(name, x + 0.14, 0.055, 0.032, "light");
        text("" + glide("total" + side, total(this.sheets[side - 1])).round().to_int(), x + 0.14, 0.096, 0.052, "light");
    }
    rect(0.0, 0.765, 1.0, 0.86, 0.05, "panel");
    text_box(this.told(), 0.04, 0.785, 0.43, 0.105, 0.04, "light");
    let b = this.roll_button();
    let on = this.can_roll() && (demo() || !this.computers());
    rect(b.x, b.y, b.w, b.h, 0.05, if on { "go" } else { "off" });
    // (In a demo, the button lights before it's pressed)
    if on && demo() && this.toss <= 0.0 && (this.rolls == 0 && this.wait < 0.6 || this.plan != () && this.plan.contains("keep") && this.plan.contains("shown")) { frame(b.x, b.y, b.w, b.h, 0.05, 0.012, "gold"); }
    text(if this.rolls == 0 { "Roll" } else { "Roll again" }, b.x + 0.19, b.y + 0.054, 0.05, "light");
    for i in 0..3 { plain_oval(b.x + b.w - 0.115 + i * 0.03, b.y + 0.042, 0.022, 0.022, if i < 3 - this.rolls { "gold" } else { fade("ink", 0.45) }); }
    this.draw_sheet();
    if this.over { fireworks(["gold", "red", "blue"], 0.35); }
}
fn draw_sheet() {
    let now = this.on_table();
    let names = lines();
    let two = sides() == 2;
    let shown = this.toss <= 0.0 && this.rolls > 0 && !this.over;
    let mine = shown && (demo() || !this.computers());
    let first = if two { 0.262 } else { 0.325 };
    let w = if two { 0.092 } else { 0.125 };
    let size = if two { 0.0305 } else { 0.036 };
    let whose = if this.over { -1 } else { this.turn - 1 };
    let turns = this.sheets[this.turn - 1];
    for i in 0..13 {
        let y = row_y(i);
        let x = if i < 6 { 0.03 } else { 0.51 };
        let open = mine && turns[i] < 0;
        rect(x, y, 0.46, 0.086, 0.03, if open { "open" } else { "row" });
        if demo() && this.plan != () && this.plan.contains("shown") && this.plan.contains("line") && this.plan.line == i { frame(x, y, 0.46, 0.086, 0.03, 0.012, "gold"); }
        if i < 6 { draw_face(i + 1, x + 0.016, y + 0.013, 0.06, "die"); }
        text_left(names[i], x + if i < 6 { 0.09 } else { 0.018 }, y + 0.045, if i < 6 { 0.034 } else { size }, if open { "ink" } else { "light" });
    }
    let low = row_y(12);
    rect(0.03, low, 0.46, 0.086, 0.03, "row");
    text_left("Bonus", 0.048, low + 0.027, size, "light");
    text_left("35 at 63", 0.048, low + 0.061, 0.034, "soft");
    for side in 0..if two { 2 } else { 1 } {
        let sheet = this.sheets[side];
        let color = side_color(side + 1);
        let at = first + side * 0.098;
        let n = numbers(sheet);
        rect(0.03 + at, low + 0.01, w, 0.066, 0.024, if n >= 63 { color } else { "slot" });
        text(if n >= 63 { "35" } else { "" + n }, 0.03 + at + w / 2.0, low + 0.044, 0.038, if n >= 63 { "light" } else { "soft" });
        for i in 0..13 {
            let x = at + if i < 6 { 0.03 } else { 0.51 };
            let y = row_y(i);
            let p = sheet[i];
            let turn = side == whose && p < 0;
            rect(x, y + 0.01, w, 0.066, 0.024, if p >= 0 { color } else if turn && mine { "light" } else { "slot" });
            if p >= 0 { text("" + p, x + w / 2.0, y + 0.044, 0.042, "light"); }
            else if turn && shown { text("" + now[i], x + w / 2.0, y + 0.044, 0.042, if !mine { "soft" } else if now[i] > 0 { "good" } else { "none" }); }
        }
    }
}
