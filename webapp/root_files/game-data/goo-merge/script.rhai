// Goo Merge. Your side is 5 squares across and 3 deep, and theirs the same, behind it. A team is #{ id, kind, level, at },
// where kind is "sword", "wand", or "shield" and `at` is a square from 0, front row first. In a fight, `fighters` has everyone's places.
// A goo of level 1 is worth 1, and each level is worth twice the one before. A stage's other side is worth `worth(stage)`.
// Each boss that's beaten leaves a gift to choose, counted in `gifts` by its id in the content. In a fight, `splash` is how full
// the one bucket of goo is that can be tipped over the other side.
// A boss gathers itself (`gather`) for a slam on everybody near it, and is `dizzy` after. The bucket on a boss who's gathering stops
// the slam, and against a boss it fills again.

// `bright` has two of your squares, others each stage, where a goo hits harder.

fn start(puzzle) {
    let game = #{ stage: 1, coins: setting("coins"), team: [], foes: [], fighters: [], shots: [], next_id: 1, chosen: -1, phase: "plan", time: 0.0, turn: 0, wait: 0.0, paid: 0, merges: 0, gifts: #{}, offers: [], splash: 0.0, bright: [], squares: [] };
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
    // One in front, and one behind
    this.bright = if this.stage > 2 { [random(5), 5 + random(5)] } else { [] };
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
        this.foe(if order[i] >= 5 && random() < 0.6 { "wand" } else if this.stage > 7 && order[i] < 5 && random() < 0.35 { "shield" } else { "sword" }, level, order[i], false);
        left -= 2.0 ** (level - 1);
        many -= 1;
        i += 1;
    }
}

fn level_of(units) { let level = 1; while 2.0 ** level <= units { level += 1; } level }
fn foe(kind, level, at, boss) { this.foes.push(#{ id: this.next_id, kind: kind, level: level, at: at, boss: boss }); this.next_id += 1; }

// The middle of a square, across and down the field.
fn place(at, mine) { [at % 5 - 2.0, if mine { 1.9 + at / 5 } else { -1.9 - at / 5 }] }

// Every five stages the fight moves on to another land
fn hue(name) { let all = content("lands"); let at = if this.phase == "won" { this.stage - 2 } else { this.stage - 1 }; all[at / 5 % all.len()][name] ?? name }
fn is_bright(at) { (this.bright ?? []).contains(at) }
fn best() { let best = 1; for t in this.team { best = max(best, t.level); } best }
// Later on, new goos come at a higher level, so there's never a pile of small ones to merge.
fn grade() { max(this.best() - 4, 1) }
fn price() { setting("price") * (2 ** (this.grade() - 1)) }
fn who(at) { for i in 0..this.team.len() { if this.team[i].at == at { return i; } } -1 }
fn free() { for at in if this.team.len() < 15 { [2, 1, 3, 0, 4, 7, 6, 8, 5, 9, 12, 11, 13, 10, 14] } else { [] } { if this.who(at) < 0 { return at; } } -1 }
fn free_back() { for at in [7, 6, 8, 5, 9, 12, 11, 13, 10, 14, 2, 1, 3, 0, 4] { if this.who(at) < 0 { return at; } } -1 }

/* ---- Gifts from bosses, and the kinds there are ---- */

// (Shield goos join at the fourth stage)
fn kinds() { if this.stage > 3 { ["sword", "wand", "shield"] } else { ["sword", "wand"] } }
fn buy_box(i) { let n = this.kinds().len(); let w = if n == 2 { 0.29 } else { 0.212 }; #{ x: 0.03 + i * (w + 0.0155), w: w } }
fn fight_box() { if this.kinds().len() == 2 { #{ x: 0.65, w: 0.32 } } else { #{ x: 0.716, w: 0.254 } } }
fn gift(id) { (this.gifts ?? #{})[id] ?? 0 }
fn gifts_due() { let had = 0; for n in (this.gifts ?? #{}).values() { had += n; } (this.stage - 1) / 5 - had }
fn offer() {
    this.phase = "gift";
    this.offers = [];
    let all = content("gifts").map(|g| g.id);
    for i in 0..3 { this.offers.push(all.remove(random(all.len()))); }
    sound("gift");
}
fn gift_named(id) { for g in content("gifts") { if g.id == id { return g; } } () }

/* ---- Planning ---- */

fn look() { camera(0.0, 12.6, 9.2, 0.0, 0.0, 0.62, 29); }

fn buttons() { [["on", if this.phase == "won" { "Stage " + this.stage } else { "Get ready again" }]] }
fn spots() {
    if this.phase == "fight" { return [#{ id: "splash", x: 0.2, y: 1.365, w: 0.6, h: 0.155, label: if (this.splash ?? 0.0) >= 1.0 { "Tip the bucket" } else { "The bucket is still filling" } }]; }
    if this.phase == "gift" { let all = []; for i in 0..3 { let g = gift_named(this.offers[i]); all.push(#{ id: "gift" + i, x: 0.08, y: 0.55 + i * 0.215, w: 0.84, h: 0.195, label: g.name + ". " + g.says }); } return all; }
    if this.phase != "plan" { return if this.wait > 0.0 { [] } else { card_spots(this.buttons()) }; }
    let all = this.squares;
    for i in 0..all.len() {
        let t = this.who(i);
        all[i].label = if t < 0 { (if this.is_bright(i) { "Shining square " } else { "Empty square " }) + (i + 1) } else { switch this.team[t].kind { "sword" => "Sword goo ", "shield" => "Shield goo ", _ => "Wand goo " } + this.team[t].level };
        all[i].drag = t >= 0;
    }
    let i = 0;
    for kind in this.kinds() { let b = this.buy_box(i); all.push(#{ id: kind, x: b.x, y: 1.365, w: b.w, h: 0.155, label: "Add a " + kind + " goo for " + counted(this.price(), "coin") }); i += 1; }
    let b = this.fight_box();
    all.push(#{ id: "fight", x: b.x, y: 1.365, w: b.w, h: 0.155, label: "Fight" });
    all
}

fn on_key(key) { if key == "f" && this.phase == "plan" { this.on_spot("fight") } else if key == "f" && this.phase == "fight" { this.on_spot("splash") } else { false } }

fn on_spot(id) {
    switch id {
        "on" => { this.phase = "plan"; this.fighters = []; sound("tap"); if this.gifts_due() > 0 { this.offer(); } return true; }
        "gift0" | "gift1" | "gift2" => {
            let g = this.offers[parse_int(id.sub_string(4))];
            if this.gifts == () { this.gifts = #{}; }
            this.gifts[g] = this.gift(g) + 1;
            this.phase = "plan"; this.offers = [];
            sound("win"); fireworks(["l1", "gold", "l3", "l7"], 0.7);
            // (Somebody with a long way behind them has a few to choose)
            if this.gifts_due() > 0 { this.offer(); }
            return true;
        }
        "splash" => {
            if (this.splash ?? 0.0) < 1.0 { sound("no"); return true; }
            this.tip();
            return true;
        }
        "sword" | "wand" | "shield" => return this.buy(id),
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
    let at = if kind != "wand" { this.free() } else { this.free_back() };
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
    this.phase = "fight"; this.splash = 0.0; this.waste = false; this.chosen = -1; this.time = 0.0; this.shots = []; this.fighters = [];
    for side in [true, false] {
        for t in if side { this.team } else { this.foes } {
            let p = place(t.at, side);
            let boss = !side && t.boss == true;
            let more = if side { (1.0 + 0.12 * this.gift(t.kind)) * if this.is_bright(t.at) { 1.4 } else { 1.0 } } else { 1.0 };
            let hp = 10.0 * strong(t.level) * (switch t.kind { "wand" => 0.6, "shield" => 2.1, _ => 1.0 }) * (if t.kind == "shield" { more } else { 1.0 });
            this.fighters.push(#{ id: t.id, mine: side, kind: t.kind, level: t.level, boss: boss, x: p[0], z: p[1], hp: hp, most: hp, hits: if t.kind == "shield" { 0.45 } else { more }, next: 0.5 + random() * 0.3, hurt: 0.0, lunge: 0.0, look: 0.0, to: -1, dx: 0.0, dz: if side { -1.0 } else { 1.0 } });
        }
    }
    sound("go");
}

// The bucket tips over wherever most of the other side stand close together
fn tip() {
    this.splash = -1.0;
    let best = (); let most = -1.0; let stopped = false;
    for f in this.fighters {
        if f.mine { continue; }
        let sum = 0.0;
        for o in this.fighters { if !o.mine && distance(o.x, o.z, f.x, f.z) < 1.6 { sum += 1.0; } }
        // (A boss about to slam comes before anybody)
        if (f.gather ?? 0.0) > 0.0 { sum += 50.0; }
        if sum > most { most = sum; best = [f.x, f.z]; }
    }
    if best == () { return; }
    let much = 7.0 * strong(max(this.best() - 1, 1)) * (1.0 + 0.4 * this.gift("bucket"));
    for i in 0..this.fighters.len() {
        let f = this.fighters[i];
        if f.mine || distance(f.x, f.z, best[0], best[1]) >= 1.6 { continue; }
        // A boss who isn't gathering himself doesn't mind at all
        let calm = f.boss == true && (f.gather ?? 0.0) <= 0.0;
        this.fighters[i].hp -= much * if calm { 0.0 } else { 1.0 }; this.fighters[i].hurt = 0.4; this.fighters[i].next += if calm { 0.0 } else { 0.8 };
        if calm { look(); rise_at("Too soon!", f.x, 2.0, f.z, 0.06, "light"); }
        if (f.gather ?? 0.0) > 0.0 {
            stopped = true;
            this.fighters[i].gather = 0.0; this.fighters[i].dizzy = 3.0; this.fighters[i].rest = 3.4;
            look(); rise_at("Stopped him!", f.x, 2.0, f.z, 0.075, "gold");
        }
    }
    // (Well timed, a good part of it is left. Too soon, it's all gone, and takes long to fill)
    if this.has_boss() { this.splash = if stopped { 0.4 } else { 0.0 }; this.waste = !stopped; }
    look();
    let at = on_screen(best[0], 0.4, best[1]);
    burst(at.x, at.y, "l2", 60); burst(at.x, at.y, "l1", 40);
    rise("Splat!", limit(at.x, 0.2, 0.8), at.y - 0.05, 0.1, "light");
    shake(0.6); sound("splat");
}

/* ---- Bosses ---- */

fn gather_long() { 1.6 }
fn slam_reach() { 1.9 }
fn has_boss() { this.fighters.some(|f| f.boss == true && !f.mine) }
// What a boss is up to, as its new self. It fights like anybody else in between, and calls two helpers at half its hearts
fn boss_turn(f, seconds) {
    f.dizzy = max((f.dizzy ?? 0.0) - seconds, 0.0);
    if f.dizzy > 0.0 { return f; }
    if f.called != true && f.hp < f.most / 2.0 {
        f.called = true; sound("go"); look(); rise_at("Help me!", f.x, 1.9, f.z, 0.07, "light");
        for s in [-1.4, 1.4] {
            let hp = 10.0 * strong(max(f.level - 3, 1));
            this.fighters.push(#{ id: 9000 + this.fighters.len(), mine: false, kind: "sword", level: max(f.level - 3, 1), boss: false, x: limit(f.x + s, -2.5, 2.5), z: f.z - 0.5, hp: hp, most: hp, hits: 1.0, next: 0.8, hurt: 0.0, lunge: 0.0, look: 0.0, to: -1, dx: 0.0, dz: 1.0 });
        }
    }
    if (f.gather ?? 0.0) > 0.0 {
        f.gather -= seconds;
        if f.gather > 0.0 { return f; }
        f.gather = 0.0; f.dizzy = 1.3; f.rest = 3.4;
        let much = 9.0 * strong(f.level);
        for k in 0..this.fighters.len() {
            let o = this.fighters[k];
            if !o.mine || distance(o.x, o.z, f.x, f.z) > slam_reach() { continue; }
            this.fighters[k].hp -= much; this.fighters[k].hurt = 0.4;
        }
        look(); let at = on_screen(f.x, 0.2, f.z); burst(at.x, at.y, "stone", 40); shake(0.6); sound("splat");
        return f;
    }
    // (Only with somebody near enough to slam)
    f.rest = (f.rest ?? 3.0) - seconds;
    if f.rest <= 0.0 && this.fighters.some(|o| o.mine && distance(o.x, o.z, f.x, f.z) < 1.7) { f.gather = gather_long(); sound("warn"); }
    f
}

fn wide(f) { if f.boss == true { 1.5 } else { 0.78 + min(f.level, 10) * 0.025 } }

fn on_frame(seconds) {
    this.wait = max(this.wait - seconds, 0.0);
    if this.phase != "fight" { return this.wait > 0.0; }
    seconds = min(seconds, 0.05);
    this.time += seconds;
    if (this.splash ?? 0.0) >= 0.0 && this.splash < 1.0 { this.splash = min((this.splash ?? 0.0) + seconds / if this.waste == true { 9.0 } else if this.time > 5.0 { 5.0 } else { 2.5 }, 1.0); if this.splash >= 1.0 { sound("full"); } }
    let n = this.fighters.len();
    for i in 0..n {
        let f = this.fighters[i];
        if f.boss == true && f.hp > 0.0 { f = this.boss_turn(f, seconds); this.fighters[i] = f; }
        let busy = (f.gather ?? 0.0) > 0.0 || (f.dizzy ?? 0.0) > 0.0;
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
        if busy {}
        else if near > reach { f.x += f.dx * 2.3 * seconds; f.z += f.dz * 2.3 * seconds; }
        else if f.next <= 0.0 {
            let much = 2.0 * strong(f.level) * (f.hits ?? 1.0) * if (o.dizzy ?? 0.0) > 0.0 { 2.0 } else { 1.0 };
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
        this.paid = (prize(this.stage) * (1.0 + 0.1 * this.gift("prize")) / 10.0).round().to_int() * 10;
        this.coins += this.paid;
        this.stage += 1;
        this.meet();
        sound("win");
        fireworks(["l1", "gold", "l3", "l7"], 0.5);
    } else if mine == 0 {
        this.phase = "lost"; this.wait = 0.9;
        // The more of them you beat, the more it pays, and always enough to do better next time
        let share = max(1.0 - theirs * 1.0 / this.foes.len(), 0.0);
        this.paid = max((prize(this.stage) * (0.25 + share * 0.5) / 10.0).round().to_int() * 10, setting("price") / 2);
        this.coins += this.paid;
        sound("lose");
    }
    if this.phase != "fight" { this.shots = []; }
}

fn finished() { false }

fn status() { "Stage " + this.stage + ". " + counted(this.coins, "coin") + (if this.phase == "fight" { ". Fighting" } else { "" }) }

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

// Ground, a paved floor with a low wall and posts, and trees, bushes, and stones around it
fn draw_yard() {
    solid_block(#{ x: 0, y: -0.5, z: 0, w: 40, h: 0.9, d: 40, color: this.hue("grass"), look: "grass" });
    solid_block(#{ x: 0, y: -0.09, z: 0, w: 5.7, h: 0.18, d: 8.5, round: 0.05, color: "stone", look: "stone" });
    solid_block(#{ x: 0, y: -0.06, z: 0, w: 6.5, h: 0.06, d: 9.0, round: 0.02, color: mix("stone", "ink", 0.35), look: "stone" });
    for s in [-1, 1] {
        for k in 0..9 { solid_block(#{ x: s * 3.02, y: 0.12, z: (k - 4) * 0.96, w: 0.3, h: 0.32 + luck(k * 3 + s + 2) * 0.1, d: 0.9, round: 0.06, turn: luck(k + s * 5 + 9) * 6 - 3, color: mix("stone", "light", luck(k + 11 * s + 20) * 0.2), look: "stone" }); }
        for x in [-3.1, 3.1] { stand_box(x, 0.0, s * 4.35, 0.46, 0.5, 0.46, mix("stone", "light", 0.15), "stone"); stand_can(x, 0.5, s * 4.35, 0.09, 1.1, 1, "light"); put_ball(x, 1.66, s * 4.35, 0.18, "star"); }
    }
    for i in 0..8 {
        let x = if i % 2 == 0 { -4.3 - i % 3 * 0.3 } else { 4.3 + i % 3 * 0.3 }; let z = -5.6 + i * 1.35;
        solid_tree(#{ x: x, y: -0.05, z: z, w: 1.5, h: 2.0, color: this.hue("leaves"), trunk: "trunk", seed: i });
        put_bush(x * 0.9, -0.05, z + 0.7, 0.7, 0.45, this.hue("leaves"));
        solid_ball(#{ x: x * 0.88, y: 0.0, z: z - 0.5, w: 0.4 + luck(i) * 0.2, h: 0.28, d: 0.34, color: "stone", look: "stone" });
    }
}

fn draw() {
    look();
    sky(this.hue("sky"), this.hue("low"));
    // The yard they meet in, kept as one thing for each land
    let yard = "yard" + this.hue("grass");
    if model(yard) { this.draw_yard(); end_model(); }
    solid_model(yard, #{ x: 0, y: 0, z: 0 });
    for s in [-1, 1] { for x in [-3.1, 3.1] { for k in 0..3 { solid_block(#{ x: x - x / 3.1 * (0.14 + k * 0.17), y: 1.36 + wave(2.2, x + s - k * 0.7) * 0.03, z: s * 4.35, w: 0.18, h: 0.42 - k * 0.07, d: 0.04, turn: wave(2.2, x - k * 0.7) * 14.0, color: if s > 0 { "mine" } else { "theirs" } }); } } }
    let tiles = [this.hue("tile"), this.hue("tile2")];
    for i in 0..15 {
        for mine in [true, false] {
            let p = place(i, mine);
            let dark = (i % 5 + i / 5) % 2 == 0;
            let color = if mine { if this.is_bright(i) && this.phase != "won" { "gold" } else { tiles[if dark { 0 } else { 1 }] } } else { if dark { "redtile" } else { "redtile2" } };
            if mine && this.chosen == i && this.phase == "plan" { color = "chosen"; }
            solid_block(#{ x: p[0], y: 0.02, z: p[1], w: 0.93, h: 0.1, d: 0.93, round: 0.04, color: color });
        }
    }
    if this.phase != "won" { for i in this.bright ?? [] { let p = place(i, true); for k in 0..4 { solid_ball(#{ x: p[0] + [-0.38, 0.38, 0.38, -0.38][k], y: 0.12 + 0.04 * wave(1.5, k * 1.6), z: p[1] + [-0.38, -0.38, 0.38, 0.38][k], size: 0.12, color: "star", look: "glow" }); } } }

    if this.phase == "fight" {
        for f in this.fighters {
            let gather = f.gather ?? 0.0;
            if gather > 0.0 {
                // Where the slam will land: a rim, and a plate that grows to meet it
                let full = 1.0 - gather / gather_long(); let r = slam_reach();
                solid_can(#{ x: f.x, y: 0.09, z: f.z, w: r * 2.0, h: 0.03, color: "#ff5a5a55" });
                solid_can(#{ x: f.x, y: 0.12, z: f.z, w: max(r * 2.0 * full, 0.1), h: 0.03, color: "#ff5a5aa0" });
                for k in 0..12 { let a = k * 0.5236; solid_ball(#{ x: f.x + sin(a) * r, y: 0.13, z: f.z + cos(a) * r, w: 0.16, h: 0.1, color: "light", look: "glow" }); }
            }
            if (f.dizzy ?? 0.0) > 0.0 { for k in 0..3 { let a = this.time * 5.0 + k * 2.094; solid_star(#{ x: f.x + sin(a) * 0.7, y: 1.75, z: f.z + cos(a) * 0.7, w: 0.3, h: 0.3, d: 0.08, turn: this.time * 200.0, color: "star", look: "glow" }); } }
            let push = sin(f.lunge / 0.2 * 3.1416) * 0.28 * (if f.kind != "wand" { 1.0 } else { -0.4 });
            one(f, f.x + f.dx * push, f.z + f.dz * push, f.mine, atan(f.dx, f.dz) * 57.29578, wide(f) * (1.0 + if gather > 0.0 { (gather_long() - gather) * 0.14 } else { 0.0 }), if (f.dizzy ?? 0.0) > 0.0 { "dizzy" } else if f.hurt > 0.0 { "surprised" } else { "angry" });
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
    badge("Stage " + playing, 0.03, 0.03, 0.27);
    coin_badge(short(this.coins), 0.66, 0.03, 0.31);
    if this.phase == "plan" {
        for at in this.bright ?? [] { if this.who(at) < 0 { let q = this.squares[at]; let s = q.w * 0.5; sign("star", q.x + q.w / 2.0 - s / 2.0, q.y + 0.015 + (q.h - s) / 2.0, s, s, "light"); } }
        let i = 0;
        for kind in this.kinds() {
            let b = this.buy_box(i);
            let x = b.x;
            let can = this.coins >= this.price() && this.team.len() < 15;
            let small = b.w < 0.25;
            rect(x, 1.365, b.w, 0.155, 0.04, if can { "button" } else { "off" });
            let g = if small { 0.085 } else { 0.11 };
            goo(#{ name: "buy" + kind, x: x + 0.015, y: 1.495 - g, size: g, color: tint(this.grade()), mood: "happy", loose: 0.3 });
            worn_picture(kind, x + g + 0.012, 1.382, 0.062, "");
            text(short(this.price()), x + b.w - (if small { 0.052 } else { 0.075 }), 1.482, if small { 0.036 } else { 0.042 }, "light");
            text("Lv " + this.grade(), x + b.w - (if small { 0.042 } else { 0.055 }), 1.413, if small { 0.03 } else { 0.036 }, "light");
            i += 1;
        }
        let b = this.fight_box();
        rect(b.x, 1.365, b.w, 0.155, 0.04, if this.team.len() > 0 { "go" } else { "off" });
        text("Fight!", b.x + b.w / 2.0, 1.443, if b.w < 0.3 { 0.06 } else { 0.07 }, "light");
        if this.stage == 4 && !this.team.some(|t| t.kind == "shield") { hint("New: shield goos! Hard to knock over", 1.272); }
        if this.stage == 3 { hint("Goos on a gold square hit harder", 1.272); }
        if this.team.len() == 0 { hint("Add goos to your side", 1.272); }
    }
    if this.phase == "fight" {
        // The bucket fills, and then it wants to be tipped
        let full = this.splash ?? 0.0;
        if full >= 0.0 {
            let on = full >= 1.0;
            let up = if on { 0.008 * (1.0 + wave(3.0, 0.0)) } else { 0.0 };
            rect(0.2 - up, 1.365 - up, 0.6 + up * 2.0, 0.155 + up * 2.0, 0.05, if on { "l1" } else { "shade" });
            if !on { bar(full, 0.38, 1.465, 0.38, 0.03, "l2"); }
            let x = 0.225; let y = 1.392;
            rect(x + 0.012, y + 0.02, 0.086, 0.085, 0.02, "stone"); oval(x + 0.004, y + 0.004, 0.102, 0.04, "tile"); oval(x + 0.014, y + 0.01, 0.082, 0.028 + 0.012 * full, "l2");
            text(if on { if this.fighters.some(|f| (f.gather ?? 0.0) > 0.0) { "Now!" } else { "Tip it!" } } else { "Goo bucket" }, if on { 0.56 } else { 0.57 }, if on { 1.443 } else { 1.42 }, if on { 0.075 } else { 0.046 }, "light");
        }
    }
    if this.phase == "gift" {
        rect(0.04, 0.36, 0.92, 0.88, 0.06, "shade"); rect(0.055, 0.375, 0.89, 0.85, 0.05, "panel");
        text("The boss left a gift!", 0.5, 0.43, 0.062, "ink"); text("Choose one to keep for good", 0.5, 0.492, 0.04, "ink");
        for i in 0..3 {
            let g = gift_named(this.offers[i]); let y = 0.55 + i * 0.215;
            rect(0.08, y, 0.84, 0.195, 0.045, "button");
            oval(0.1, y + 0.03, 0.135, 0.135, "light");
            if g.wear != () { worn_picture(g.wear, 0.12, y + 0.05, 0.095, ""); } else { sign(g.sign, 0.122, y + 0.053, 0.09, 0.09, g.color); }
            text_left(g.name, 0.26, y + 0.07, 0.054, "light"); text_left(g.says, 0.26, y + 0.13, fits(g.says, 0.6, 0.038), "light");
            let had = this.gift(g.id); if had > 0 { text_right("x" + (had + 1), 0.9, y + 0.07, 0.045, "gold"); }
        }
    }
    if (this.phase == "won" || this.phase == "lost") && this.wait <= 0.0 {
        let won = this.phase == "won";
        draw_card(#{ title: if won { "Victory!" } else { "So close!" }, good: won, goo: "l1", says: "+" + counted(short(this.paid), "coin") }, this.buttons());
    }
}

/* ---- A demo ---- */
// The stage before a boss is gone into with coins to spend: two alike are merged, a goo is added, and then they fight

fn watch_start() {
    this.stage = [4, 9, 14, 19][random(4)]; this.team = []; this.meet();
    let left = worth(this.stage) * 0.8; let i = 0;
    for at in [2, 7, 1, 3, 6, 8] { let level = max(level_of(left * [0.3, 0.3, 0.2, 0.2, 0.15, 0.15][i]), 1); this.team.push(#{ id: this.next_id, kind: if at > 4 { "wand" } else { this.kinds()[if at == 2 { this.kinds().len() - 1 } else { 0 }] }, level: level, at: at }); this.next_id += 1; i += 1; }
    this.coins = this.price() * 7; this.acts = 0;
}
fn next_press() {
    if this.phase == "fight" { return if (this.splash ?? 0.0) >= 1.0 && (!this.has_boss() || this.fighters.some(|f| (f.gather ?? 0.0) > 0.0 && f.gather < 1.3)) { #{ act: ["spot", "splash"], aim: 0.4 } } else { () }; }
    if this.phase == "gift" { return #{ act: ["spot", "gift" + random(3)], aim: 2.0 }; }
    if this.phase != "plan" {
        if this.wait > 0.0 { return (); }
        this.acts += 1;
        return if this.acts > 3 { ["wait", 1.5] } else { #{ act: ["spot", "on"], aim: 2.5 } };
    }
    if this.acts > 2 { return "next"; }
    for a in this.team { for b in this.team { if a.at > b.at && a.kind == b.kind && a.level == b.level { return ["carry", "c" + a.at, "c" + b.at]; } } }
    if this.coins >= this.price() && this.free() >= 0 {
        // Whoever there's a match for comes first
        let few = ""; for t in this.team { if t.level == this.grade() { few = t.kind; } }
        return #{ act: ["spot", if few != "" { few } else { this.kinds()[random(this.kinds().len())] }], aim: 0.6 };
    }
    // Somebody strong onto each shining square
    for at in this.bright ?? [] {
        let best = -1; let there = this.who(at);
        for i in 0..this.team.len() { if !this.is_bright(this.team[i].at) && (this.team[i].kind == "wand") == (at > 4) && (best < 0 || this.team[i].level > this.team[best].level) { best = i; } }
        if best >= 0 && (there < 0 || this.team[there].level < this.team[best].level) { return ["carry", "c" + this.team[best].at, "c" + at]; }
    }
    #{ act: ["spot", "fight"], aim: 1.0 }
}
