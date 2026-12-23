// Goo Merge. Your side is 5 squares across and 3 deep, and theirs the same, behind it. A team is #{ id, kind, level, at },
// where kind is "sword" or "wand" and `at` is a square from 0, front row first. In a fight, `fighters` has everyone's places.
// A goo of level 1 is worth 1, and each level is worth twice the one before. A stage's other side is worth `worth(stage)`.

fn start(puzzle) {
    let game = #{ stage: 1, coins: setting("coins"), team: [], foes: [], fighters: [], shots: [], next_id: 1, chosen: -1, phase: "plan", time: 0.0, turn: 0, wait: 0.0, paid: 0, merges: 0, squares: [] };
    game.meet();
    look();
    for i in 0..15 {
        let p = place(i, true);
        let a = on_screen(p[0] - 0.48, 0.0, p[1] - 0.48);
        let b = on_screen(p[0] + 0.48, 0.0, p[1] + 0.48);
        let c = on_screen(p[0] - 0.48, 0.0, p[1] + 0.48);
        game.squares.push(#{ id: "c" + i, x: min(a.x, c.x), y: a.y - 0.03, w: b.x - c.x, h: b.y - a.y + 0.03 });
    }
    game
}

fn worth(stage) { 3.0 * 1.21 ** (stage - 1) + 1.3 * (stage - 1) }
fn prize(stage) { ((worth(stage + 1) - worth(stage)) * setting("price") / 10.0).round().to_int() * 10 }
fn strong(level) { 2.1 ** (level - 1) }

// The other side of a stage. Every fifth has a boss that's worth half of it.
fn meet() {
    this.foes = [];
    let left = worth(this.stage);
    let many = min(3 + this.stage / 2, 12);
    let order = shuffled([0, 1, 2, 3, 4]);
    for at in shuffled([5, 6, 7, 8, 9]) { order.push(at); }
    for at in shuffled([10, 11, 12, 13, 14]) { order.push(at); }
    let boss = this.stage % 5 == 0;
    if boss { let level = level_of(left * 0.55); this.foe("sword", level, 7, true); left -= 2.0 ** (level - 1); many = max(many - 2, 2); }
    let i = 0;
    while many > 0 && left >= 1.0 {
        let level = level_of(if many == 1 { left } else { left / many * (0.7 + random() * 0.8) });
        while boss && [6, 7, 8].contains(order[i]) { i += 1; }
        if i >= order.len() { break; }
        this.foe(if order[i] >= 5 && random() < 0.6 { "wand" } else { "sword" }, level, order[i], false);
        left -= 2.0 ** (level - 1);
        many -= 1;
        i += 1;
    }
}

fn level_of(units) { let level = 1; while 2.0 ** level <= units { level += 1; } level }
fn foe(kind, level, at, boss) { this.foes.push(#{ id: this.next_id, kind: kind, level: level, at: at, boss: boss }); this.next_id += 1; }

// The middle of a square, across and down the field.
fn place(at, mine) { [at % 5 - 2.0, if mine { 1.9 + at / 5 } else { -1.9 - at / 5 }] }

fn best() { let best = 1; for t in this.team { best = max(best, t.level); } best }
// Later on, new goos come at a higher level, so there's never a pile of small ones to merge.
fn grade() { max(this.best() - 4, 1) }
fn price() { setting("price") * (2 ** (this.grade() - 1)) }
fn who(at) { for i in 0..this.team.len() { if this.team[i].at == at { return i; } } -1 }
fn free() { for at in if this.team.len() < 15 { [2, 1, 3, 0, 4, 7, 6, 8, 5, 9, 12, 11, 13, 10, 14] } else { [] } { if this.who(at) < 0 { return at; } } -1 }
fn free_back() { for at in [7, 6, 8, 5, 9, 12, 11, 13, 10, 14, 2, 1, 3, 0, 4] { if this.who(at) < 0 { return at; } } -1 }

/* ---- Planning ---- */

fn look() { camera(0.0, 12.6, 9.2, 0.0, 0.0, 0.62, 29); }

fn spots() {
    if this.phase == "fight" { return []; }
    if this.phase != "plan" { return if this.wait > 0.0 { [] } else { [#{ id: "on", x: 0.2, y: 0.86, w: 0.6, h: 0.13, label: if this.phase == "won" { "Stage " + this.stage } else { "Get ready again" } }] }; }
    let all = this.squares;
    for i in 0..all.len() {
        let t = this.who(i);
        all[i].label = if t < 0 { "Empty square " + (i + 1) } else { (if this.team[t].kind == "sword" { "Sword goo " } else { "Wand goo " }) + this.team[t].level };
        all[i].drag = t >= 0;
    }
    all.push(#{ id: "sword", x: 0.03, y: 1.365, w: 0.29, h: 0.155, label: "Add a sword goo for " + this.price() + " coins" });
    all.push(#{ id: "wand", x: 0.34, y: 1.365, w: 0.29, h: 0.155, label: "Add a wand goo for " + this.price() + " coins" });
    all.push(#{ id: "fight", x: 0.65, y: 1.365, w: 0.32, h: 0.155, label: "Fight" });
    all
}

fn on_key(key) { if key == "f" && this.phase == "plan" { this.on_spot("fight") } else { false } }

fn on_spot(id) {
    switch id {
        "on" => { this.phase = "plan"; this.fighters = []; sound("tap"); return true; }
        "sword" | "wand" => return this.buy(id),
        "fight" => {
            if this.team.len() == 0 { sound("no"); rise("Add a goo first", 0.5, 1.2, 0.06, "warn"); return true; }
            this.begin_fight();
            return true;
        }
        _ => {}
    }
    // Chosen one after the other, for keys and controllers, and for anyone who'd rather tap
    let at = parse_int(id.sub_string(1));
    if this.chosen < 0 { if this.who(at) >= 0 { this.chosen = at; sound("tap"); return true; } return false; }
    let from = this.chosen;
    this.chosen = -1;
    if from != at { this.put(from, at); }
    true
}

fn on_drop(id, over) {
    this.chosen = -1;
    if over == "" || !over.starts_with("c") || !id.starts_with("c") || over == id { return true; }
    this.put(parse_int(id.sub_string(1)), parse_int(over.sub_string(1)));
    true
}

fn put(from, to) {
    let a = this.who(from);
    let b = this.who(to);
    if a < 0 { return; }
    if b < 0 { this.team[a].at = to; sound("tap"); return; }
    if this.team[a].kind == this.team[b].kind && this.team[a].level == this.team[b].level {
        this.team[b].level += 1;
        this.team[b].id = this.next_id;
        this.next_id += 1;
        this.merges += 1;
        let level = this.team[b].level;
        this.team.remove(a);
        sound("merge");
        let s = this.squares[to];
        burst(s.x + s.w / 2, s.y + s.h / 2, tint(level), 22);
        rise("Level " + level, s.x + s.w / 2, s.y, 0.06, "light");
        return;
    }
    this.team[a].at = to;
    this.team[b].at = from;
    sound("tap");
}

fn buy(kind) {
    let at = if kind == "sword" { this.free() } else { this.free_back() };
    if at < 0 { sound("no"); rise("Merge to make room", 0.5, 1.2, 0.06, "warn"); return true; }
    if this.coins < this.price() { sound("no"); rise("Fight for more coins", 0.5, 1.2, 0.06, "warn"); return true; }
    this.coins -= this.price();
    this.team.push(#{ id: this.next_id, kind: kind, level: this.grade(), at: at });
    this.next_id += 1;
    sound("tap");
    true
}

/* ---- Fighting ---- */

fn begin_fight() {
    this.phase = "fight"; this.chosen = -1; this.time = 0.0; this.shots = []; this.fighters = [];
    for side in [true, false] {
        for t in if side { this.team } else { this.foes } {
            let p = place(t.at, side);
            let boss = !side && t.boss == true;
            let hp = 10.0 * strong(t.level) * (if t.kind == "wand" { 0.6 } else { 1.0 });
            this.fighters.push(#{ id: t.id, mine: side, kind: t.kind, level: t.level, boss: boss, x: p[0], z: p[1], hp: hp, most: hp, next: 0.5 + random() * 0.3, hurt: 0.0, lunge: 0.0, look: 0.0, to: -1, dx: 0.0, dz: if side { -1.0 } else { 1.0 } });
        }
    }
    sound("go");
}

fn wide(f) { if f.boss == true { 1.5 } else { 0.78 + min(f.level, 10) * 0.025 } }

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "fight" { return this.wait > 0.0; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    let n = this.fighters.len();
    for i in 0..n {
        let f = this.fighters[i];
        f.hurt = max(f.hurt - seconds, 0.0);
        f.lunge = max(f.lunge - seconds, 0.0);
        f.next -= seconds;
        // Looks around for the closest a few times a second, and whenever someone falls
        f.look -= seconds;
        if f.look <= 0.0 || f.to >= n {
            f.look = 0.25 + i * 0.004;
            f.to = -1;
            let near = 99.0;
            for j in 0..n {
                let o = this.fighters[j];
                if o.mine == f.mine { continue; }
                let d = distance(o.x, o.z, f.x, f.z);
                if d < near { near = d; f.to = j; }
            }
        }
        let who = f.to;
        if who < 0 { break; }
        let o = this.fighters[who];
        let near = max(distance(o.x, o.z, f.x, f.z), 0.01);
        f.dx = (o.x - f.x) / near;
        f.dz = (o.z - f.z) / near;
        let reach = if f.kind == "wand" { 4.6 } else { (wide(f) + wide(o)) / 2.0 + 0.2 };
        if near > reach { f.x += f.dx * 2.3 * seconds; f.z += f.dz * 2.3 * seconds; }
        else if f.next <= 0.0 {
            let much = 2.0 * strong(f.level);
            f.lunge = 0.2;
            if f.kind == "wand" {
                f.next = 0.95;
                this.shots.push(#{ mine: f.mine, x: f.x, z: f.z, to: o.id, much: much * 0.95, left: 1.5 });
                sound("shot");
            } else { f.next = 0.7; this.fighters[who].hp -= much; this.fighters[who].hurt = 0.14; sound("hit"); }
        }
        // Side by side, not on top of each other
        this.turn += 1;
        for k in 1..5 {
            let j = (i + k * (1 + this.turn % 5)) % n;
            if j == i { continue; }
            let o = this.fighters[j];
            if abs(o.x - f.x) > 1.4 || abs(o.z - f.z) > 1.4 { continue; }
            let gap = max(distance(o.x, o.z, f.x, f.z), 0.05);
            let room = (wide(f) + wide(o)) / 2.0 * 0.92;
            if gap < room { f.x += (f.x - o.x) / gap * min(room - gap, 0.09); f.z += (f.z - o.z) / gap * min(room - gap, 0.09); }
        }
        f.x = limit(f.x, -2.6, 2.6);
        f.hp = this.fighters[i].hp;
        f.hurt = max(f.hurt, this.fighters[i].hurt);
        this.fighters[i] = f;
    }
    this.fly(seconds);
    this.fall();
    true
}

fn fly(seconds) {
    let i = 0;
    while i < this.shots.len() {
        let s = this.shots[i];
        s.left -= seconds;
        let to = -1;
        for j in 0..this.fighters.len() { if this.fighters[j].id == s.to && this.fighters[j].mine != s.mine { to = j; break; } }
        if to < 0 || s.left <= 0.0 { this.shots.remove(i); continue; }
        let o = this.fighters[to];
        let far = max(distance(o.x, o.z, s.x, s.z), 0.01);
        if far < 0.35 { this.fighters[to].hp -= s.much; this.fighters[to].hurt = 0.14; sound("hit"); this.shots.remove(i); continue; }
        s.x += (o.x - s.x) / far * 9.0 * seconds;
        s.z += (o.z - s.z) / far * 9.0 * seconds;
        this.shots[i] = s;
        i += 1;
    }
}

fn fall() {
    let i = 0;
    while i < this.fighters.len() {
        let f = this.fighters[i];
        if f.hp > 0.0 { i += 1; continue; }
        this.fighters.remove(i);
        for k in 0..this.fighters.len() { this.fighters[k].look = 0.0; }
        look();
        let at = on_screen(f.x, 0.4, f.z);
        burst(at.x, at.y, if f.mine { tint(f.level) } else { bad_tint(f.level) }, if f.boss { 50 } else { 16 });
        if f.boss { shake(0.7); }
        sound("pop");
    }
    let mine = 0;
    let theirs = 0;
    for f in this.fighters { if f.mine { mine += 1; } else { theirs += 1; } }
    if theirs == 0 {
        this.phase = "won"; this.wait = 0.9;
        this.paid = prize(this.stage);
        this.coins += this.paid;
        this.stage += 1;
        this.meet();
        sound("win");
        for k in 0..4 { burst(0.2 + k * 0.2, 0.5, ["l1", "gold", "l3", "l7"][k], 20); }
    } else if mine == 0 {
        this.phase = "lost"; this.wait = 0.9;
        // The more of them you beat, the more it pays, and always enough to do better next time
        let share = 1.0 - theirs * 1.0 / this.foes.len();
        this.paid = max((prize(this.stage) * (0.25 + share * 0.5) / 10.0).round().to_int() * 10, setting("price") / 2);
        this.coins += this.paid;
        sound("lose");
    }
    if this.phase != "fight" { this.shots = []; }
}

fn finished() { false }

fn short(n) { if n >= 10000000 { "" + (n / 1000000) + "M" } else if n >= 10000 { "" + (n / 1000) + "K" } else { "" + n } }

fn status() { "Stage " + this.stage + ". " + this.coins + " coins" + (if this.phase == "fight" { ". Fighting" } else { "" }) }

/* ---- Drawing ---- */

fn tint(level) { "l" + ((level - 1) % 8 + 1) }
fn bad_tint(level) { "f" + ((level - 1) % 4 + 1) }

fn dressed(kind, level) {
    let all = [[], ["beanie"], ["horns"], ["horns", "cape"], ["top_hat", "bow_tie"], ["crown"], ["crown", "cape"], ["halo", "wings"]][min(level - 1, 7)];
    all.push(kind);
    all
}

fn one(t, x, z, mine, turn, size, mood) {
    let hurt = t.hurt != () && t.hurt > 0.0;
    let color = if mine { tint(t.level) } else { bad_tint(t.level) };
    let wears = if mine { dressed(t.kind, t.level) } else { [if t.boss == true { "crown" } else { "horns" }, t.kind] };
    if t.boss == true { wears.push("cape"); }
    solid_goo(#{ name: (if mine { "m" } else { "t" }) + t.id, x: x, y: 0.08, z: z, w: size, h: size * 0.94, turn: turn, color: if hurt { mix(color, "light", 0.6) } else { color }, mood: mood, eyes: if mine { "round" } else { "slits" }, wears: wears });
}

fn number(level, x, z, size, mine) {
    let at = on_screen(x + size * 0.42, 0.1, z + size * 0.4);
    oval(at.x - 0.03, at.y - 0.03, 0.06, 0.06, if mine { "mine" } else { "theirs" });
    text("" + level, at.x, at.y + 0.001, if level > 9 { 0.034 } else { 0.042 }, "light");
}

fn draw() {
    look();
    sky("sky", "low");
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 0.9, d: 40, color: "grass", look: "grass" });
    solid_block(#{ x: 0, y: -0.09, z: 0, w: 5.7, h: 0.18, d: 8.5, round: 0.05, color: "stone", look: "stone" });
    for i in 0..15 {
        for mine in [true, false] {
            let p = place(i, mine);
            let dark = (i % 5 + i / 5) % 2 == 0;
            let color = if mine { if dark { "tile" } else { "tile2" } } else { if dark { "redtile" } else { "redtile2" } };
            if mine && this.chosen == i && this.phase == "plan" { color = "chosen"; }
            solid_block(#{ x: p[0], y: 0.02, z: p[1], w: 0.93, h: 0.1, d: 0.93, round: 0.04, color: color });
        }
    }
    for i in 0..8 {
        let x = if i % 2 == 0 { -3.9 - i % 3 * 0.3 } else { 3.9 + i % 3 * 0.3 };
        let z = -5.6 + i * 1.35;
        solid_can(#{ x: x, y: 0.4, z: z, w: 0.3, h: 0.9, color: "trunk", look: "wood" });
        solid_ball(#{ x: x, y: 1.25, z: z, w: 1.35, h: 1.2, color: "leaves", look: "grass" });
    }

    if this.phase == "fight" {
        for f in this.fighters {
            let push = sin(f.lunge / 0.2 * 3.1416) * 0.28 * (if f.kind == "sword" { 1.0 } else { -0.4 });
            one(f, f.x + f.dx * push, f.z + f.dz * push, f.mine, atan(f.dx, f.dz) * 57.29578, wide(f), if f.hurt > 0.0 { "surprised" } else { "angry" });
        }
        for s in this.shots { solid_ball(#{ x: s.x, y: 0.5, z: s.z, size: 0.26, color: if s.mine { "shot" } else { "badshot" }, look: "glow" }); }
        for f in this.fighters {
            let at = on_screen(f.x, wide(f) + 0.35, f.z);
            let w = if f.boss { 0.2 } else { 0.1 };
            rect(at.x - w / 2, at.y - 0.008, w, 0.018, 0.009, "shade");
            plain_rect(at.x - w / 2 + 0.003, at.y - 0.005, (w - 0.006) * max(f.hp / f.most, 0.0), 0.012, if f.mine { "good" } else { "warn" });
        }
    } else {
        let moved = drag();
        let held_at = if moved == () || !moved.id.starts_with("c") { -1 } else { parse_int(moved.id.sub_string(1)) };
        let match_with = if held_at >= 0 { held_at } else { this.chosen };
        let w = if match_with >= 0 { this.who(match_with) } else { -1 };
        for t in this.team {
            let p = place(t.at, true);
            let size = wide(t);
            if t.at == held_at {
                let s = this.squares[t.at];
                let g = on_ground(s.x + s.w / 2 + moved.dx, s.y + s.h * 0.55 + moved.dy, 0.0);
                if g != () { p = [g.x, g.z]; }
            }
            // The ones it can merge with have a light under them
            if w >= 0 && this.team[w].id != t.id && this.team[w].kind == t.kind && this.team[w].level == t.level { solid_can(#{ x: p[0], y: 0.09, z: p[1], w: 0.92, h: 0.04, color: "star", look: "glow" }); }
            let g = grow("m" + t.id);
            one(t, p[0], p[1], true, 20, max(size * g, 0.05), if this.phase == "won" { "joy" } else if this.phase == "lost" { "sad" } else { "happy" });
        }
        for t in this.team { if t.at != held_at { let p = place(t.at, true); number(t.level, p[0], p[1], wide(t), true); } }
        for t in this.foes { let p = place(t.at, false); one(t, p[0], p[1], false, 0, wide(t), "angry"); }
        for t in this.foes { let p = place(t.at, false); number(t.level, p[0], p[1], wide(t), false); }
    }
    this.over();
}

fn over() {
    let playing = if this.phase == "won" { this.stage - 1 } else { this.stage };
    rect(0.03, 0.03, 0.27, 0.085, 0.042, "shade");
    text("Stage " + playing, 0.165, 0.073, 0.05, "light");
    rect(0.66, 0.03, 0.31, 0.085, 0.042, "shade");
    oval(0.677, 0.046, 0.054, 0.054, "gold");
    text(short(this.coins), 0.84, 0.073, 0.048, "light");
    if this.phase == "plan" {
        let i = 0;
        for kind in ["sword", "wand"] {
            let x = 0.03 + i * 0.31;
            let can = this.coins >= this.price() && this.team.len() < 15;
            rect(x, 1.365, 0.29, 0.155, 0.04, if can { "button" } else { "off" });
            goo(#{ name: "buy" + kind, x: x + 0.015, y: 1.385, size: 0.11, color: tint(this.grade()), mood: "happy", loose: 0.3 });
            if kind == "sword" { line(x + 0.135, 1.455, x + 0.18, 1.395, 0.012, "light"); line(x + 0.133, 1.43, x + 0.158, 1.449, 0.01, "gold"); }
            else { line(x + 0.14, 1.455, x + 0.168, 1.415, 0.011, "trunk"); oval(x + 0.156, 1.385, 0.036, 0.036, "star"); }
            text(short(this.price()), x + 0.215, 1.482, 0.042, "light");
            text("Lv " + this.grade(), x + 0.235, 1.413, 0.036, "light");
            i += 1;
        }
        rect(0.65, 1.365, 0.32, 0.155, 0.04, if this.team.len() > 0 { "go" } else { "off" });
        text("Fight!", 0.81, 1.443, 0.07, "light");
        if this.team.len() == 0 { rect(0.14, 1.23, 0.72, 0.085, 0.042, "shade"); text("Add goos to your side", 0.5, 1.273, 0.05, "light"); }
    }
    if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 {
        let won = this.phase == "won";
        rect(0.09, 0.42, 0.82, 0.61, 0.06, "shade");
        rect(0.11, 0.44, 0.78, 0.57, 0.05, "panel");
        text(if won { "Victory!" } else { "So close!" }, 0.5, 0.53, 0.08, if won { "button" } else { "theirs" });
        goo(#{ name: "cheer", x: 0.4, y: 0.585, size: 0.18, color: "l1", mood: if won { "joy" } else { "sad" } });
        oval(0.36, 0.782, 0.05, 0.05, "gold");
        text_left("+" + short(this.paid), 0.425, 0.807, 0.056, "ink");
        rect(0.2, 0.86, 0.6, 0.13, 0.05, "button");
        text(if won { "Stage " + this.stage } else { "Get ready again" }, 0.5, 0.925, 0.055, "light");
    }
}
