// Goo Castaway. X goes east, Z goes south, and heights are Y, as on the land the engine makes from an island's `parts`.
// `isle` is the island's number: 0 is the first one, made by hand in `content.isles`, and those past it come from make().
// `place` is "isle" or "cave". `things` are what can be picked up, opened, or used: k is what, `back` when it's there again
// (on the game's own clock), and `open` that a gate is out of the way. `camp` holds what you've put down, `pieces` what you
// have to put down, and `bag` what you carry. `next` is the one clear thing to do next, worked out anew when `fresh` is set.
// Nothing that's needed is ever used up: tools and lens pieces are kept apart from the bag, and all the rest grows back.

fn deg() { 57.29578 }
fn theme() { #{ button_ink: "light", star: "gold", closed: "off" } }
fn day_long() { setting("day_seconds") }
fn rnd(i, k) { let v = sin(i * 12.9898 + k * 78.233 + 1.7) * 43758.5453; v - v.floor() }
fn high_tide() { 0.38 }
fn wades() { 0.5 }
fn turned(from, wanted, most) { let d = (wanted - from) % 6.2831853; if d > 3.14159265 { d -= 6.2831853; } if d < -3.14159265 { d += 6.2831853; } from + limit(d, 0.0 - most, most) }

fn start(puzzle) {
    let g = #{
        mode: "walk", isle: 0, place: "isle", x: 0.0, z: 0.0, y: 0.0, face: 0.0, pace: 0.0, yaw: 0.0, yaw_to: 0.0, time: 0.0, day: 0.2, days: 1, sea: 0.0,
        bag: #{}, tools: [], pieces: [], book: [], pages: [], shards: [], made: 0, ate: false, fed: 0.6, rest: 1.0, water: 0, power: "", left: 0.0, grip: 1.0,
        things: [], camp: [], folk: [], friends: [], gates: 0, lit: false, whales: false, home_lit: false, came: false, ended: "", slept: false, done: [], won: 0, best: 0, kept: #{}, info: #{},
        next: (), wants: (), heading: "", fresh: true, think: 0.0, path: [], shut: [], lead: false, aim: (), wait: 0.0, near: -1, close: [], look: 0.0, slab: [], show: (), page: 0, hold: (), spin: 0.0, squeeze: (), dry: [0.0, 0.0], drift: (),
        stick: (), pull: [0.0, 0.0], down: (), fade: 0.0, after: "", note: "", note_time: 0.0, coins: 0, talk: [], said: 0, quiet: 0.0, told: [], tick: 0.0, moved: 0.0, flash: 0.0, still: 0.0
    };
    g.more_to_know();
    g.land_on(0);
    g.tell("start");
    g
}

// What little stories need to know. (A game saved before there were any gets it when it's opened)
fn more_to_know() {
    this.side = ""; this.chats = #{}; this.moss = 0; this.moss_day = 2; this.answers = []; this.hat = ""; this.blooms = []; this.bloomed = 0.0; this.wet = false; this.wet_till = 0.0; this.dance = 0.0; this.glide = false;
    if this.isle == 0 && this.things.len() > 0 { let d = isle_data(0); for i in this.things.len()..d.things.len() { this.things.push(new_thing(d.things[i])); } }
}
fn new_thing(t) {
    let one = #{ k: t[0], x: t[1], z: t[2], y: 0.0, back: 0.0 };
    if t.len() > 3 { let more = t[3]; for key in more.keys() { one[key] = more[key]; } }
    one.y = land_high(if one.cave ?? false { "cave" } else { "isle" }, one.x, one.z);
    one
}

/* ---- Islands ---- */

fn isle_data(n) { make_level(n + 1) }

// Goes ashore on an island, with what was left there the last time
fn land_on(n) {
    let keep = #{ camp: this.camp, lit: this.lit, shards: this.shards, taken: [] };
    if this.things.len() > 0 { for t in this.things { keep.taken.push(if t.open ?? false { 1 } else { 0 }); } this.kept["i" + this.isle] = keep; }
    let d = isle_data(n);
    this.wants = (); this.isle = n; this.place = "isle"; this.path = []; this.lead = false; this.power = ""; this.left = 0.0; this.drift = (); this.squeeze = ();
    this.info = #{ name: d.name, wide: d.wide * 1.0, deep: d.deep * 1.0, look: d.look, start: d.start, pieces: d.pieces ?? 10, seed: d.seed, clear: d.clear };
    this.ground();
    this.things = [];
    for t in d.things { this.things.push(new_thing(t)); }
    let old = this.kept["i" + n];
    this.camp = []; this.lit = false; this.shards = [];
    if old != () { this.camp = old.camp; this.lit = old.lit; this.shards = old.shards; for i in 0..min(this.things.len(), old.taken.len()) { if old.taken[i] == 1 { this.things[i].open = true; } } this.kept.remove("i" + n); }
    if n == 0 { for i in 0..this.things.len() { let t = this.things[i]; if t.after != () && this.done.contains(t.after) { this.things[i].after = (); } } }
    this.folk = [];
    for f in d.folk { this.folk.push(#{ k: f[0], x: f[1], z: f[2], hx: f[1], hz: f[2], trust: 0, run: 0.0, tx: f[1], tz: f[2], y: 0.0, face: 0.0 }); }
    this.x = d.start[0]; this.z = d.start[1]; this.dry = [this.x, this.z]; this.y = land_high("isle", this.x, this.z);
    this.near = -1; this.close = []; this.tick = 0.0; this.goes = -1; this.fresh = true; this.asks = (); this.next = (); this.shut = this.gates_shut();
}

fn colors_of(look) {
    let k = |n, c, f, l| #{ name: n, color: c, cliff: f, look: l };
    let grass = switch look { "frost" => ["snowy", "icerock"], "ash" => ["ashgrass", "darkrock"], "coral" => ["reefgrass", "redrock"], "moss" => ["mossy", "rock"], _ => ["grass", "rock"] };
    let shore = switch look { "ash" => "blacksand", "coral" => "pinksand", _ => "sand" };
    [k.call("grass", grass[0], grass[1], "grass"), k.call("sand", shore, "sandrock", "sand"), k.call("rock", "rocky", "rock", "rock"), k.call("snow", "snow", "icerock", "plain"), k.call("ash", "ash", "darkrock", "rock"), k.call("lava", "lava", "lava", "glow"), k.call("mud", "mud", "mudrock", "grass"), k.call("path", if look == "ash" { "ashpath" } else { "path" }, "sandrock", "sand")]
}

// The land under everything, made again whenever the game is opened
fn ground() {
    let v = this.isle + 1;
    if new_land("isle", v) {
        let d = isle_data(this.isle);
        // (Making an island makes its land too)
        if new_land("isle", v) { lay_isle(v, d); }
    }
    if this.isle == 0 && new_land("cave", 1) {
        let c = content("cave");
        land("cave", 1, #{ wide: c.wide, deep: c.deep, step: 0.5, base: 2.7, rough: 0.16, seed: 4, ragged: 0.3, parts: c.parts, solid: c.solid,
            kinds: [#{ name: "wall", color: "caverock", cliff: "cavecliff", look: "rock" }, #{ name: "floor", color: "cavefloor", cliff: "cavecliff", look: "rock" }, #{ name: "moss", color: "cavemoss", cliff: "cavecliff", look: "grass" }] });
    }
}

// Trees, ferns, and stones: always the same ones on the same island. Each is [what, x, z, y, size, how wide it stands in the way].
// They come in squares of 20 by 20, each made once
// The land of an island, with what stands on it that nobody can walk through
fn lay_isle(v, d) {
    land("isle", v, #{ wide: d.wide, deep: d.deep, step: 0.6, base: -3.0, rough: 0.1, seed: d.seed, ragged: 0.22, kinds: colors_of(d.look), shore: #{ kind: "sand", over: "grass", to: 0.72 }, parts: d.parts });
    let solid = [];
    for s in scatter(d) { if s[5] > 0.0 { solid.push([s[1], s[2], s[5]]); } }
    for b in d.blocks { solid.push(b); }
    land_block("isle", solid);
}
fn scatter(d) { let all = []; for cx in 0..(d.wide / 20.0).to_int() + 1 { for cz in 0..(d.deep / 20.0).to_int() + 1 { all += scatter_at(d, cx, cz); } } all }
fn scatter_at(d, cx, cz) {
    let all = []; let seed = d.seed; let left = cx * 20.0; let top = cz * 20.0; let clear = [];
    for c in d.clear { if c[0] > left - c[2] && c[0] < left + 20.0 + c[2] && c[1] > top - c[2] && c[1] < top + 20.0 + c[2] { clear.push(c); } }
    for k in 0..31 {
        let i = (cx * 7 + cz) * 31 + k;
        let x = left + rnd(i, seed) * 20.0; let z = top + rnd(i, seed + 5) * 20.0;
        if x < 3.0 || z < 3.0 || x > d.wide - 3.0 || z > d.deep - 3.0 { continue; }
        let y = land_high("isle", x, z);
        if y < 0.62 { continue; }
        let kind = land_kind("isle", x, z);
        if kind == "path" || kind == "lava" { continue; }
        let s = land_slope("isle", x, z);
        if abs(s[0]) + abs(s[1]) > 0.75 { continue; }
        let free = true;
        for c in clear { let dx = c[0] - x; let dz = c[1] - z; if dx * dx + dz * dz < c[2] * c[2] { free = false; break; } }
        if !free { continue; }
        let r = rnd(i, seed + 9); let size = 0.8 + rnd(i, seed + 11) * 0.5;
        let what = switch kind {
            "sand" => if r < 0.42 { "palm" } else if r < 0.55 { "stone" } else if r < 0.62 { "tuft" } else { "" },
            "snow" => if r < 0.45 { "pine" } else if r < 0.6 { "snowstone" } else { "" },
            "ash" => if r < 0.22 { "dead" } else if r < 0.5 { "blackstone" } else { "" },
            "rock" => if r < 0.3 { "stone" } else { "" },
            "mud" => if r < 0.3 { "gloomtree" } else if r < 0.62 { "reeds" } else if r < 0.8 { "caps" } else { "fern" },
            _ => switch d.look { "frost" => if r < 0.5 { "pine" } else if r < 0.62 { "snowstone" } else { "" }, "ash" => if r < 0.3 { "dead" } else if r < 0.45 { "blackstone" } else if r < 0.6 { "tuft" } else { "" }, "coral" => if r < 0.35 { "coral" } else if r < 0.6 { "palm" } else if r < 0.75 { "flowers" } else { "" },
                _ => if y > 2.4 { if r < 0.2 { "tree" } else if r < 0.5 { "flowers" } else if r < 0.6 { "stone" } else { "tuft" } } else if r < 0.36 { "palm" } else if r < 0.58 { "tree" } else if r < 0.8 { "fern" } else if r < 0.9 { "flowers" } else { "stone" } }
        };
        if what == "" { continue; }
        let wide = switch what { "palm" => 0.2, "tree" | "pine" | "gloomtree" | "dead" => 0.28, "stone" | "blackstone" | "snowstone" => 0.42 * size, "coral" => 0.3, _ => 0.0 };
        // (Nothing that stands in the way comes close to another, so nobody is ever shut in)
        if wide > 0.0 { let tight = x < left + 1.05 || z < top + 1.05 || x > left + 18.95 || z > top + 18.95; for o in all { if o[5] > 0.0 && abs(o[1] - x) < 2.1 && abs(o[2] - z) < 2.1 && distance(o[1], o[2], x, z) < 2.1 { tight = true; break; } } if tight { continue; } }
        all.push([what, x, z, y, size, wide]);
    }
    all
}

/* ---- Islands without end ---- */

// Each has three pieces of its lamp, every one behind something a goo can get past, and a small dark lighthouse
fn make(plan) {
    let n = plan.number; let looks = ["meadow", "coral", "frost", "moss", "ash"];
    let wide = plan.wide.round(); let deep = (wide * 0.92).round(); let cx = wide / 2.0; let cz = deep / 2.0;
    let parts = [#{ x: cx, z: cz, w: wide * 0.74, d: deep * 0.72, h: 0.95, soft: 0.35, kind: "grass" }, #{ x: cx, z: deep * 0.8, w: wide * 0.42, d: deep * 0.24, h: 0.55, soft: 0.5, kind: "sand" }];
    let begin = [cx, deep * 0.83];
    let things = [["flat", begin[0] + 3.0, begin[1] - 2.0], ["boat", begin[0] - 3.5, begin[1] + 2.2], ["spring", cx, cz + 1.0]];
    parts.push(#{ x: cx, z: cz + 1.0, w: 4.4, d: 3.6, h: -0.7, soft: 0.6, ragged: 0.1 });
    let clear = [[begin[0], begin[1], 5.0], [cx, cz + 1.0, 3.2]]; let blocks = [[begin[0] + 3.0, begin[1] - 2.0, 0.8]];
    // The places around the middle, in some order: one for each piece, one for the lighthouse, and the rest for what grows
    let spin = random() * 0.5 - 0.25; let spots = [];
    for a in shuffled([0.62, 1.55, 2.5, 3.78, 4.73, 5.6]) { let q = a + spin; let far = 0.255 + random() * 0.03; spots.push([cx + sin(q) * wide * far, cz + cos(q) * deep * far * 0.98, q]); }
    let kinds = shuffled(["fire", "ice", "bramble", "crack", "islet", "dig", "climb"]); let pieces = 3 + min((n - 1) / 3, 2);
    // (The first made island is an easy one)
    if plan.hard < 0.05 { kinds = ["fire", "dig", "crack"]; }
    let hot = false;
    for i in 0..pieces {
        let p = spots[i]; let q = p[2]; let k = kinds[i]; let x = p[0]; let z = p[1];
        // (The way in looks toward the middle, or toward the front, where it can be seen)
        let inx = 0.0 - sin(q); let inz = 0.0 - cos(q); if k == "crack" || inz < -0.2 { inz = abs(inz); }
        let long = distance(0, 0, inx, inz); inx /= long; inz /= long;
        if k == "islet" {
            x = cx + sin(q) * wide * 0.44; z = cz + cos(q) * deep * 0.43;
            parts.push(#{ x: x, z: z, w: 7.5, d: 7.0, h: 0.95, soft: 0.5, kind: "sand" });
            parts.push(#{ way: [[cx + sin(q) * wide * 0.28, cz + cos(q) * deep * 0.27, 0.5], [cx + sin(q) * wide * 0.34, cz + cos(q) * deep * 0.33, -0.42], [cx + sin(q) * wide * 0.40, cz + cos(q) * deep * 0.39, -0.42], [x, z, 0.9]], w: 2.4, soft: 0.6, kind: "sand" });
            things.push(["shard", x, z, #{ n: i }]);
        } else if k == "dig" {
            things.push(["dig", x, z, #{ n: i, holds: "shard" }]);
        } else if k == "crack" {
            // A ring of rock with a hollow in it
            parts.push(#{ x: x, z: z, w: 11.0, d: 10.0, h: 3.4, soft: 0.16, kind: "rock", ragged: 0.12 });
            parts.push(#{ x: x, z: z, w: 5.6, d: 5.0, h: 1.0, soft: 0.2, kind: "grass", ragged: 0.1 });
            things.push(["crack", x + inx * 6.3, z + inz * 5.9, #{ to: [x + inx * 1.3, z + inz * 1.2] }]); things.push(["crack", x + inx * 1.5, z + inz * 1.4, #{ to: [x + inx * 6.6, z + inz * 6.2], back_side: true }]);
            things.push(["shard", x - inx * 0.9, z - inz * 0.7, #{ n: i }]);
        } else if k == "climb" {
            // A tall rock, for whoever has had some mint
            parts.push(#{ x: x, z: z, w: 8.4, d: 8.0, h: 5.4, soft: 0.12, kind: "grass", ragged: 0.08 });
            things.push(["climb", x + inx * 5.0, z + inz * 4.8, #{ to: [x + inx * 1.6, z + inz * 1.5] }]);
            things.push(["shard", x - inx * 1.0, z - inz * 0.9, #{ n: i }]);
        } else {
            // A hill with one way up, and something in it
            parts.push(#{ x: x, z: z, w: 10.0, d: 9.4, h: 3.5, soft: 0.13, kind: if k == "ice" { "snow" } else if k == "fire" { "ash" } else { "grass" }, ragged: 0.12 });
            parts.push(#{ way: [[x + inx * 9.4, z + inz * 9.0, 1.0], [x + inx * 2.4, z + inz * 2.3, 3.5]], w: 2.6, soft: 0.25, kind: "path", ragged: 0.05 });
            things.push([k, x + inx * 4.6, z + inz * 4.4, #{ r: 1.15 }]);
            things.push(["shard", x - inx * 1.4, z - inz * 1.3, #{ n: i }]);
            if k == "ice" { hot = true; }
        }
        clear.push([x, z, 5.4]); clear.push([x + inx * 6.0, z + inz * 6.0, 3.0]);
    }
    // The lighthouse, on a rise of its own
    let p = spots[5];
    parts.push(#{ x: p[0], z: p[1], w: 9.0, d: 8.4, h: 2.0, soft: 0.8, kind: "grass", ragged: 0.1 });
    things.push(["tower", p[0], p[1]]); blocks.push([p[0], p[1], 1.0]); clear.push([p[0], p[1], 4.0]);
    // What grows here
    let grow = ["wood", "wood", "stone", "stone", "vine", "leaf", "leaf", "fruit", "fruit", "shell", "shell", "mint", "mint", "glowcap", "plum", "feather", "clay", "crystal", "coco", "cloth"];
    for i in 0..3 { grow.push(if hot { "pepper" } else { "fruit" }); }
    if !hot { grow.push("pepper"); }
    for i in 0..grow.len() {
        for t in 0..12 {
            let q = random() * 6.2832; let far = 0.08 + random() * 0.24; let x = cx + sin(q) * wide * far; let z = cz + cos(q) * deep * far;
            if grow[i] == "shell" || grow[i] == "wood" { x = begin[0] + (random() - 0.5) * wide * 0.32; z = begin[1] + (random() - 0.6) * 5.0; }
            let ok = true; for c in clear { if distance(c[0], c[1], x, z) < c[2] * if i < 2 { 0.4 } else { 0.9 } { ok = false; break; } }
            if ok { things.push([grow[i], x, z]); clear.push([x, z, 1.6]); break; }
        }
    }
    let look = plan.look;
    let d = #{ name: name_of(n), wide: wide, deep: deep, look: look, seed: plan.seed % 900 + 7, parts: parts, things: things, blocks: blocks, clear: clear, start: begin, folk: [[["moth", "crab", "frog", "goat"][n % 4], spots[4][0] * 0.4 + cx * 0.6, spots[4][1] * 0.4 + cz * 0.6]], pieces: pieces };
    // Tried out before anybody goes there: everything can be walked to at low tide, once its gate is open
    lay_isle(n, d);
    let links = []; for t in things { if t[0] == "crack" || t[0] == "climb" { links.push([t[1], t[2], t[3].to[0], t[3].to[1]]); } }
    // (What grows where nobody gets to is left out, so long as there's enough of what's needed)
    let kept = []; let there = [];
    for t in things {
        let reach = switch t[0] { "boat" | "tower" => 2.4, "flat" | "spring" => 1.9, _ => 1.0 };
        let grows = about(t[0]) != ();
        if grows && land_high("isle", t[1], t[2]) < high_tide() + 0.05 { continue; }
        let how = #{ size: 0.42, climb: 0.9, least: -0.7, links: links, near: reach };
        if land_way("isle", begin, [t[1], t[2]], how).len() == 0 { if grows { continue; } return (); }
        // (And back again)
        if t[0] == "shard" && land_way("isle", [t[1], t[2]], begin, how).len() == 0 { return (); }
        kept.push(t); there.push(t[0]);
    }
    for need in ["wood", "shell", "pepper", "vine", "stone", "fruit", "mint"] { if !there.contains(need) { return (); } }
    d.things = kept;
    d
}
fn name_of(n) { let a = ["Dozy", "Little", "Upside", "Marmalade", "Button", "Lantern", "Feather", "Snoring", "Whistling", "Biscuit", "Teacup", "Wobbly", "Moonlit", "Patchwork", "Tumble", "Honeycomb"]; let b = ["Rock", "Isle", "Key", "Holm", "Cay", "Atoll", "Reach"]; a[(n * 7) % 16] + " " + b[(n * 3) % 7] }

/* ---- What you carry ---- */

fn count(k) { this.bag[k] ?? 0 }
fn gain(k, n) { this.bag[k] = min(this.count(k) + n, 20); }
fn lose(k, n) { this.bag[k] = max(this.count(k) - n, 0); }
fn about(k) { content("items")[k] }
fn most_water() { if this.tools.contains("jug") { 5 } else { 3 } }
fn has_flame() { this.power == "fire" || this.tools.contains("torch") || this.count("pepper") > 0 || this.count("stew") > 0 }
// (In a demo the computer plays, so it says who Blue is rather than "you")
fn named(says) { if demo() { for w in [["Your", "Blue's"], ["You have", "Blue has"], ["You can", "Blue can"], ["You float", "Blue floats"], ["You glow", "Blue glows"], ["You made", "Blue made"], ["you'll stick", "Blue will stick"], ["you want", "Blue wants"], ["you like", "Blue likes"], ["you'd like", "Blue would like"], ["make you quicker", "make Blue quicker"], ["hurt you.", "hurt."], ["your bed", "the bed"]] { says.replace(w[0], w[1]); } } says }
// Makes sure there's a flame, eating something hot when there's no torch
fn flame() { if this.power == "fire" || this.tools.contains("torch") { return; } if this.count("pepper") > 0 { this.eat("pepper"); } else { this.eat("stew"); } }

fn eat(k) {
    let a = about(k);
    if a.food == () || this.count(k) < 1 { return; }
    this.lose(k, 1); this.ate = true; this.fresh = true;
    this.fed = min(this.fed + a.food, 1.0);
    if a.power != () { this.power = a.power; this.left = a.lasts * 1.0; this.say_so(named(content("powers")[a.power].says)); } else { this.say_so("Tasty!"); }
    sound("eat"); this.flash = 1.0;
}

/* ---- Making things on a flat stone ---- */

// Every two or three things make something: a recipe, a dish when it's all food, a plant in a pot, or an odd little thing
fn makes(parts) {
    let list = parts.map(|p| p); list.sort();
    let key = ""; for p in list { key += if key == "" { p } else { "+" + p }; }
    let known = content("recipes")[key];
    if known != () { return #{ id: known, key: key }; }
    let foods = 0; let power = ""; let clay = 0; let plant = "";
    for p in list { let a = about(p); if a.food != () { foods += 1; if a.power != () { power = a.power; } if a.dish == () { plant = p; } } if p == "clay" { clay += 1; } }
    if foods == list.len() { return #{ id: switch power { "fire" => "stew", "glow" => "glowsoup", "grip" => "mintroll", "float" => "fluff", _ => "mash" }, key: key }; }
    if clay > 0 && plant != "" { return #{ id: "pot", grows: plant, key: key }; }
    #{ id: "curio", parts: list, key: key }
}
fn piece_about(id) { content("pieces")[id] }
fn name_made(m) { switch m.id { "curio" => { let a = about(m.parts[0]).name; let b = about(m.parts[m.parts.len() - 1]).name; if a == b { "Pile of " + a.to_lower() } else { a + " and " + b.to_lower() } } "pot" => about(m.grows).name + " in a pot", _ => what_is(m.id).name } }
fn what_is(id) { content("pieces")[id] ?? content("tools")[id] ?? content("items")[id] }

fn craft() {
    if this.slab.len() < 2 { return; }
    let parts = this.slab; let m = makes(parts);
    for p in parts { this.lose(p, 1); }
    this.slab = []; this.made += 1; this.fresh = true; this.show = m; this.tick = 0.0;
    let id = m.id;
    if id != "curio" && id != "pot" && !this.book.contains(m.key) { this.book.push(m.key); }
    if content("tools")[id] != () { if this.tools.contains(id) { for p in parts { this.gain(p, 1); } } else { this.tools.push(id); } sound("star"); }
    else if content("items")[id] != () { this.gain(id, 1); sound("make"); }
    else { m.from = parts; this.pieces.push(m); sound("make"); }
}
// Puts a few things on the stone at once, as when one asks for what the next thing takes
fn ready_for(parts) { let need = #{}; for p in parts { need[p] = (need[p] ?? 0) + 1; } for p in need.keys() { if this.count(p) < need[p] { return p; } } "" }

/* ---- Your camp ---- */

fn camp_spot() { if this.camp.len() == 0 { return this.info.start; } for c in this.camp { if c.m.id == "campfire" || c.m.id == "bed" { return [c.x, c.z + 1.4]; } } [this.camp[0].x, this.camp[0].z + 1.4] }
fn ahead() { [this.x + sin(this.look_way()) * 1.7, this.z + cos(this.look_way()) * 1.7] }
fn look_way() { this.face }
fn can_put() {
    if this.place != "isle" { return false; }
    let p = this.ahead();
    if land_high("isle", p[0], p[1]) < high_tide() + 0.05 { return false; }
    for t in this.things { if abs(t.x - p[0]) < 1.5 && abs(t.z - p[1]) < 1.5 && !(t.open ?? false) && t.after == () && about(t.k) == () { return false; } }
    for c in this.camp { if distance(c.x, c.z, p[0], p[1]) < 0.7 { return false; } }
    this.camp.len() < 90
}
fn put_down() {
    if !this.can_put() { sound("no"); this.say_so(if this.place != "isle" { "Outside would be nicer" } else { "Not here. Try a clear, dry spot" }); return; }
    let p = this.ahead();
    this.camp.push(#{ m: this.hold, x: p[0], z: p[1], y: land_high("isle", p[0], p[1]), turn: this.spin, ripe: 0.0 });
    this.hold = (); this.mode = "walk"; this.fresh = true; sound("put");
    let id = this.camp[this.camp.len() - 1].m.id;
    if this.isle == 0 { if id == "basket" && distance(p[0], p[1], 104.0, 101.0) < 7.5 { this.group_done("nest"); } if (id == "chime" || id == "drum") && this.told.contains("hello") && this.on_beach(p[0], p[1]) { this.group_done("tune"); } }
    if this.camp.len() == 1 { this.tell("camp"); }
}
// What's taken down goes back with your pieces, whole
fn take_up(i) { let c = this.camp[i]; this.pieces.push(c.m); this.camp.remove(i); this.near = -1; this.fresh = true; sound("pick"); this.say_so("Back in your bag"); }
// Or all the way back to what it was made of
fn take_apart(i) { let m = this.pieces[i]; for p in m.from { this.gain(p, 1); } this.pieces.remove(i); sound("pick"); this.say_so("Everything's back in your bag"); }

fn by_fire() { if this.place != "isle" { return false; } for c in this.camp { if abs(c.x - this.x) < 7.0 && abs(c.z - this.z) < 7.0 { return true; } } false }

/* ---- Rest, days, and nights ---- */

fn evening() { this.day > 0.68 && this.day < 0.97 }
fn dark_now() { this.day > 0.72 && this.day < 0.97 }
fn sleep() {
    this.lead = false; this.path = [];
    // (Until whatever the next thing to do waits for, or else the morning, or the tide)
    let g = this.goal_now();
    this.after = if g != () && g.till != () { g.till } else if this.day > 0.6 || this.rest < 0.35 { "morning" } else { "tide" };
    this.mode = "sleep"; this.fade = 0.0; sound("sleep");
}
fn woke() {
    this.mode = "walk"; this.fresh = true; this.slept = true;
    if this.after == "tide" {
        // On to when the water has turned
        let was = this.sea; for i in 0..60 { this.on_with(2.0); if was < 0.0 && this.sea > 0.25 || was >= 0.0 && this.sea < -0.25 { break; } }
        this.rest = min(this.rest + 0.3, 1.0);
        this.say_so(if this.sea < 0.0 { "The tide went out" } else { "The tide came in" });
        return;
    }
    if this.after == "carried" { let p = this.camp_spot(); this.place = "isle"; this.x = p[0]; this.z = p[1]; }
    if this.after == "dusk" { for i in 0..400 { if this.evening() { break; } this.on_with(2.0); } this.rest = 1.0; this.say_so("Good evening! The fireflies are out"); return; }
    if this.after == "night" { for i in 0..400 { if this.day > 0.79 && this.day < 0.84 { break; } this.on_with(2.0); } this.rest = 1.0; this.whales = true; this.say_so("Look up!"); return; }
    if this.day <= 0.12 { this.on_with(day_long() * 0.13); }
    while this.day > 0.12 { this.on_with(2.0); }
    this.rest = 1.0;
    if this.after == "carried" { this.tell_again("carried"); } else { this.say_so("Good morning! Day " + this.days); }
    if this.lit && this.isle == 0 && !this.came { this.came = true; this.tell("back"); }
}
fn on_with(dt) {
    this.time += dt; this.day += dt / day_long();
    if this.day >= 1.0 { this.day -= 1.0; this.days += 1; this.morning(); }
    this.sea = limit(sin(this.time * 0.0449 + 2.2) * 1.7, -1.0, 1.0) * high_tide();
}
// Friends leave something at camp each morning
fn morning() {
    this.fresh = true;
    if this.friends.contains("crab") { this.gain(["shell", "wood", "cloth", "stone"][this.days % 4], 2); this.gain("shell", 1); }
    if this.friends.contains("frog") { for i in 0..this.camp.len() { this.camp[i].ripe = 0.0; } }
}
fn tell_again(part) { this.say_lines(content("tale")[part]); }

/* ---- Moving about ---- */

fn on_place() { if this.place == "cave" { "cave" } else { "isle" } }
fn high(x, z) { land_high(this.on_place(), x, z) }
fn sea_here() { if this.place == "cave" { -9.0 } else { this.sea } }
fn gates_shut() { let all = []; let cave = this.place == "cave"; for t in this.things { if t.r != () && !(t.open ?? false) && (t.cave ?? false) == cave { all.push([t.x, t.z, t.r]); } } all }
// (Kept, since it's asked for in every moment)
fn walker() { #{ size: 0.42, climb: 1.05, least: if this.lifted() > -90.0 { -99.0 } else { this.sea_here() - wades() }, floats: this.lifted(), avoid: if this.power == "fly" { [] } else { this.shut } } }

fn step_on(dt) {
    let way = this.steer(); let force = distance(0, 0, way[0], way[1]);
    let c = cos(this.yaw); let s = sin(this.yaw);
    let dx = way[0] * c - way[1] * s; let dz = way[0] * s + way[1] * c;
    if force > 0.05 { this.path = []; this.lead = false; if this.asks != () { this.asks.then = "look"; } this.aim = (); this.wait = 0.0; }
    else if this.path.len() > 0 {
        let p = this.path[0]; let far = distance(this.x, this.z, p[0], p[1]);
        if far < 0.16 || (this.path.len() > 1 && far < 0.4 && p.len() < 3) { this.path.remove(0); if p.len() > 2 { this.through(p); } this.wait = 0.0; }
        else { force = min(far * 4.0, 1.0); dx = (p[0] - this.x) / far; dz = (p[1] - this.z) / far; force = max(force, 0.4); dx *= force; dz *= force; }
    }
    if this.path.len() == 0 && force <= 0.05 { this.pace = 0.0; this.grip = min(this.grip + dt * 0.8, 1.0); }
    let at = land_slope(this.on_place(), this.x, this.z); let steep = distance(0, 0, at[0], at[1]);
    // (A way that was found is kept to, where a stray foot would slip)
    let how = this.walker(); if this.path.len() > 0 { how.climb = 1.5; }
    if force > 0.05 {
        let kind = land_kind(this.on_place(), this.x, this.z);
        let fast = setting("speed") * (0.8 + 0.12 * this.fed + 0.13 * this.rest);
        let shoes = this.tools.contains("sandshoes"); if shoes && (kind == "sand" || kind == "snow" || kind == "path") { fast *= 1.25; } if kind == "snow" && this.power != "fire" && !shoes { fast *= 0.62; }
        if kind == "mud" { fast *= 0.85; } if this.power == "fly" { fast *= 2.0; } else if this.glide ?? false { fast *= 1.4; }
        if this.y < this.sea_here() - 0.12 && this.power != "float" { fast *= 0.75; }
        if this.water > 0 { fast *= 0.94; }
        let step = fast * dt; let old = [this.x, this.z];
        let to = land_walk(this.on_place(), this.x, this.z, dx * step, dz * step, how);
        let went = distance(old[0], old[1], to[0], to[1]);
        let rises = at[0] * dx + at[1] * dz;
        if went < step * force * 0.45 && this.path.len() == 0 && this.grip > 0.0 && (rises > 0.9 || this.high(this.x + dx * 0.6, this.z + dz * 0.6) - this.y > 0.55) {
            // Sticks to the cliff and goes up it, as long as its grip lasts
            how.climb = 60.0;
            let up = 1.9 * dt / sqrt(1.0 + steep * steep) + 0.35 * dt;
            to = land_walk(this.on_place(), this.x, this.z, dx * up, dz * up, how);
            this.grip -= dt * (if this.power == "grip" { 0.12 } else { 0.5 }) * (if this.friends.contains("goat") { 0.6 } else { 1.0 });
            this.look = 1.0; this.flash = max(this.flash, 0.2);
        } else if steep < 1.2 { this.grip = min(this.grip + dt * 0.8, 1.0); }
        this.x = to[0]; this.z = to[1]; this.pace = distance(old[0], old[1], this.x, this.z) / max(dt, 0.001);
        this.face = turned(this.face, atan(dx, dz), dt * 11.0); this.moved += this.pace * dt;
        // (Held up by something it can't get past: it stops, rather than walking on the spot)
        if this.path.len() > 0 { if this.pace < 0.6 { this.wait += dt; if this.wait > 1.2 { this.stopped(); } } else { this.wait = 0.0; } }
    }
    // Where it's too steep to stand, it slides down
    let air = this.power == "fly" || (this.glide ?? false);
    if steep > 1.35 && !air && this.path.len() == 0 && (this.grip <= 0.0 || force <= 0.05) { let to = land_walk(this.on_place(), this.x, this.z, 0.0 - at[0] / steep * 3.4 * dt, 0.0 - at[1] / steep * 3.4 * dt, how); this.x = to[0]; this.z = to[1]; }
    let g = this.high(this.x, this.z);
    let floor = if this.power == "float" { max(g, this.sea_here() + 0.05) } else { g };
    // (With wings, whoever walks off something high comes down slowly. Up on a whale, it's high over everything)
    this.glide = this.tools.contains("wings") && this.place == "isle" && this.path.len() == 0 && this.power != "fly" && this.y > max(floor, this.sea_here()) + if this.glide ?? false { 0.12 } else { 0.7 };
    if this.power == "fly" { let up = max(g, this.sea_here()) + 5.0; this.y += (up - this.y) * min(dt * 1.6, 1.0); return; }
    if this.glide { this.y -= dt * 1.3; return; }
    if this.tools.contains("seeds") && this.isle == 0 && this.place == "isle" && this.moved - (this.bloomed ?? 0.0) > 2.2 && land_kind("isle", this.x, this.z) == "grass" {
        this.bloomed = this.moved; let near = false; for b in this.blooms { if abs(b[0] - this.x) < 1.6 && abs(b[1] - this.z) < 1.6 { near = true; break; } }
        if !near { if this.blooms.len() > 110 { this.blooms.remove(0); } this.blooms.push([this.x + wave(3.0, this.moved) * 0.5, this.z + wave(4.0, this.moved) * 0.5, (this.moved * 7.0).to_int() % 4]); }
    }
    this.y = if this.y > floor + 0.05 { max(this.y - dt * 7.5, floor) } else { this.y + (floor - this.y) * min(dt * 16.0, 1.0) };
    if g > high_tide() + 0.12 && this.place == "isle" && steep < 1.0 { this.dry = [this.x, this.z]; }
    if g < this.sea_here() - wades() - 0.12 && this.power != "float" { this.drift = 0.0; this.lead = false; this.path = []; sound("splash"); this.say_so("The water carries you back"); }
}
// The sea is kind: it takes you back to where you last stood on dry ground
fn drift_on(dt) {
    let far = distance(this.x, this.z, this.dry[0], this.dry[1]);
    if far < 0.3 { this.drift = (); this.y = this.high(this.x, this.z); this.fresh = true; return; }
    let step = min(6.0 * dt, far);
    this.x += (this.dry[0] - this.x) / far * step; this.z += (this.dry[1] - this.z) / far * step;
    this.y = max(this.high(this.x, this.z), this.sea - 0.25 + wave(2.2, 0) * 0.08);
}

/* ---- Finding the way, for a tap or the next thing to do ---- */

// (A crack that's still closed goes from nowhere)
fn links(shut) { let all = []; if this.place == "isle" { for t in this.things { if t.k == "climb" { if shut && this.power != "grip" { all.push([-99.0, -99.0, -99.0, -99.0]); } else { all.push([t.x, t.z, t.to[0], t.to[1]]); } } } } let cave = this.place == "cave"; for i in 0..this.things.len() { let t = this.things[i]; if t.k == "crack" && (t.cave ?? false) == cave { if shut && t.lock != () && !(t.open ?? false) { all.push([-99.0, -99.0, -99.0, -99.0]); } else { all.push([t.x, t.z, t.to[0], t.to[1]]); } } } all }
fn crack_at(n) { let cave = this.place == "cave"; let k = 0; if !cave { for i in 0..this.things.len() { if this.things[i].k == "climb" { if k == n { return i; } k += 1; } } } for i in 0..this.things.len() { let t = this.things[i]; if t.k == "crack" && (t.cave ?? false) == cave { if k == n { return i; } k += 1; } } -1 }
// Through a crack that's on the way
fn through(p) { let i = this.crack_at(p[2]); if i >= 0 { this.squeeze_in(i); } }
fn find_way(x, z, close, shut, low) {
    let how = #{ size: 0.42, climb: 0.9, least: if this.power == "float" || this.power == "fly" { -99.0 } else { (if low { 0.0 - high_tide() } else { this.sea_here() }) - wades() + 0.06 }, floats: if this.power == "fly" { 99.0 } else if this.power == "float" { this.sea_here() } else { -99.0 }, near: close, links: this.links(shut), avoid: if shut { this.shut } else { [] } };
    this.search(this.on_place(), [this.x, this.z], [x, z], how, close + " " + shut + low)
}
// Looking for a way takes a while, so when it's thinking it looks for one each moment, and what it found is kept till it's done
fn search(place, from, to, how, more) {
    if this.asks == () || this.asks.left < 0 { return land_way(place, from, to, how); }
    let key = place + " " + from[0] + " " + from[1] + " " + to[0] + " " + to[1] + " " + more;
    if key in this.asks.ways { return this.asks.ways[key]; }
    if this.asks.left == 0 { throw "later"; }
    this.asks.left -= 1;
    let way = land_way(place, from, to, how); this.asks.ways[key] = way; way
}
// Starts to think about the next thing to do, and what comes then: "look", "lead" there, or "arrive"
fn ask(then) { this.fresh = false; this.asks = #{ x: this.x, z: this.z, then: then, ways: #{}, left: -1 }; }
// (It thinks from where it stood when it began, however far it has walked by now)
fn think_on() {
    let x = this.x; let z = this.z; let wants = this.wants; let n = (); let on = (); let done = false;
    this.asks.left = 1; this.x = this.asks.x; this.z = this.asks.z;
    try {
        n = this.next_thing();
        if this.asks.then == "lead" && n != () && (n.job == "walk" || n.job == "use") {
            on = this.find_way(n.x, n.z, n.close, true, false);
            if on.len() == 0 { on = #{ low: this.find_way(n.x, n.z, n.close, true, true) }; }
        }
        done = true;
    } catch (e) { if e != "later" { throw e; } }
    this.x = x; this.z = z;
    if !done { this.wants = wants; this.asks.left = -1; return; }
    let then = this.asks.then; this.asks = (); this.next = n; this.think = 0.4;
    if then == "lead" { this.lead_there(n, on); } else if then == "arrive" { this.got_there(n); }
}
fn walk_to(x, z, close) {
    this.shut = this.gates_shut();
    this.path = this.find_way(x, z, close, true, false);
    this.wait = 0.0;
    this.path.len() > 0
}
// Goes to the next thing by itself: what it's heading for is in `aim`
fn lead_on() { this.lead = true; this.path = []; this.aim = (); this.wait = 0.0; this.ask("lead"); }
fn lead_there(n, way) {
    if n == () { this.lead = false; return; }
    if n.job != "walk" && n.job != "use" { this.lead = false; this.do_job(n); return; }
    if type_of(way) == "array" { this.path = way; return; }
    // Only at low tide: as near as the water lets it, and then it waits
    way = way.low;
    let least = this.sea_here() - wades() + 0.1; let on = [];
    for p in way { if this.high(p[0], p[1]) < max(least, 0.0) { break; } on.push(p); if p.len() > 2 { break; } }
    this.path = on;
    if way.len() == 0 { this.lead = false; this.say_so("No way there from here"); } else if on.len() == 0 { this.lead = false; this.say_so("Waiting for low tide. A rest makes it quicker"); }
}
// (Held up near enough is as good as there)
fn stopped() { this.path = []; this.wait = 0.0; if this.lead { this.arrived(); } }

/* ---- The next thing to do ---- */

fn thing_named(k, n) { for i in 0..this.things.len() { let t = this.things[i]; if t.k == k && (n < 0 || t.n == n) { return i; } } -1 }
fn there(t) { !(t.open ?? false) && t.back <= this.time }
fn seek(k) {
    let best = -1; let near = 99999.0; let cave = this.place == "cave";
    for i in 0..this.things.len() { let t = this.things[i]; if t.k != k || (t.cave ?? false) != cave { continue; } let d = distance(t.x, t.z, this.x, this.z); if t.far ?? false { if d > 16.0 { continue; } d += 30.0; } d += max(t.back - this.time, 0.0) * 4.0; if d < near { near = d; best = i; } }
    best
}
fn to_thing(i, says, icon, close) { let t = this.things[i]; #{ to: -1, says: says, icon: icon, job: "use", at: i, x: t.x, z: t.z, close: close, cave: t.cave ?? false } }
fn fetch(k, says) {
    let i = this.seek(k);
    if i < 0 { // (Only in the cave from here, or only outside it)
        for j in 0..this.things.len() { if this.things[j].k == k && !(this.things[j].far ?? false) { i = j; break; } }
    }
    if i < 0 { return (); }
    let n = this.to_thing(i, says, k, 0.55); n.job = "walk"; n
}
fn make_next(id, parts, says) {
    let lacks = this.ready_for(parts);
    if lacks != "" { let n = this.fetch(lacks, says + ": find " + about(lacks).a); if n != () { n.parts = parts; } return n; }
    let i = this.seek("flat"); if i < 0 { i = this.thing_named("flat", -1); }
    let n = this.to_thing(i, says + " on a flat stone", id, 1.5); n.parts = parts; n
}
fn goal_now() {
    let has = |list, one| list.contains(one);
    if this.hold != () { return #{ says: "Put it down where you like", icon: this.hold.id, job: "put", x: this.x, z: this.z, close: 1.0, cave: false }; }
    if this.isle == 0 {
        if (this.side ?? "") != "" { let n = this.side_next(); if n != () { return n; } this.side = ""; }
        if this.made == 0 { return this.make_next("campfire", ["stone", "wood"], "Make a campfire"); }
        if this.camp.len() == 0 && this.pieces.len() > 0 { return this.place_next(0, "Put your campfire where you'd like to live"); }
        if !this.ate { if this.count("fruit") > 0 { return this.eat_next("fruit", "Eat the sunfruit in your bag"); } return this.fetch("fruit", "Find something to eat"); }
        if !has.call(this.pages, 0) { return this.to_thing(this.thing_named("page", 0), "Read the letter in the bottle", "page", 1.2); }
        if !this.slept {
            if !this.any_rest("bed") { let i = this.piece_at("bed"); if i >= 0 { return this.place_next(i, "Put your bed down at camp"); } return this.make_next("bed", ["leaf", "leaf"], "Make a leaf bed"); }
            return this.rest_next("Try out your bed", "morning");
        }
        if !has.call(this.pages, 1) { if !has.call(this.tools, "digger") { return this.make_next("digger", ["shell", "wood"], "Make a digger"); } return this.to_thing(this.thing_named("dig", 1), "Dig between the leaning palms", "digger", 0.9); }
        if !has.call(this.pages, 2) { if !has.call(this.tools, "key") { return this.friend_next("crab", "Clack has the key"); } return this.to_thing(this.thing_named("hut", 2), "Unlock Linnet's hut", "key", 2.9); }
        if !has.call(this.shards, 0) { return this.to_thing(this.thing_named("shard", 0), "Look by the waterfall", "shard", 0.9); }
        if !has.call(this.shards, 7) {
            if !has.call(this.friends, "moth") { if !this.evening() { return this.rest_next("Lull comes out at night. Rest until dusk", "dusk"); } return this.friend_next("moth", "Lull is by the flowers"); }
            return this.to_thing(this.thing_named("shard", 7), "See what Lull found", "shard", 0.9);
        }
        if !has.call(this.shards, 6) { return this.to_thing(this.thing_named("shard", 6), "Look in the cave", "shard", 0.9); }
        if !has.call(this.shards, 1) { return this.to_thing(this.thing_named("shard", 1), "Climb to the top, where it's coldest", "shard", 0.9); }
        if !has.call(this.shards, 2) { return this.to_thing(this.thing_named("shard", 2), "Look in the volcano, where it's hottest", "shard", 0.9); }
        if !has.call(this.shards, 8) {
            if !has.call(this.friends, "goat") { return this.friend_next("goat", "Cleat knows how to climb"); }
            return this.to_thing(this.thing_named("shard", 8), "Climb the tall rock", "shard", 0.9);
        }
        if !has.call(this.shards, 5) {
            if !has.call(this.friends, "frog") { return this.friend_next("frog", "Plip hides in the swamp"); }
            if !has.call(this.done, "kids") { return this.group_next("kids"); }
            return this.to_thing(this.thing_named("shard", 5), "Take Plip's thank-you", "shard", 0.9);
        }
        if !has.call(this.shards, 3) {
            if !has.call(this.friends, "turtle") { return this.friend_next("turtle", "Barge knows the way"); }
            if !has.call(this.done, "nest") {
                let i = this.piece_at("basket"); if i < 0 { return this.make_next("basket", ["vine", "vine"], "Barge needs a nest. Weave a basket"); }
                if this.place == "isle" && distance(this.x, this.z, 104.0, 101.0) < 5.0 { return this.place_next(i, "Put the basket down for Barge"); }
                let n = this.to_thing(this.thing_named("shard", 3), "Bring the basket to Turtle Key", "basket", 3.0); n.job = "walk"; return n;
            }
            return this.to_thing(this.thing_named("shard", 3), "Look in the nest", "shard", 0.9);
        }
        if !has.call(this.shards, 4) { for t in ["bar1", "bar2", "bar3"] { if !has.call(this.done, t) { return this.to_thing(this.group_at(t), if t == "bar1" { "Cross the sand at low tide, and dig" } else { "Dig at the next cross" }, "digger", 0.9); } } }
        if !has.call(this.shards, 9) { return this.to_thing(this.thing_named("shard", 9), "Something shines on Lonely Rock, over the sea", "shard", 0.9); }
        if !has.call(this.tools, "lens") { return this.to_thing(this.near_flat(), "Put the lens together on a flat stone", "lens", 1.5); }
        if !this.lit { if !this.has_flame() { return this.fetch("pepper", "The lamp needs a flame: find a pepper"); } let i = this.thing_named("tower", -1); let n = this.to_thing(i, "Bring the lens to the lighthouse", "lens", 2.1); if !has.call(this.done, "stairs") && distance(this.x, this.z, 106.0, 21.0) < 9.0 { return this.group_next("stairs"); } return n; }
        if !this.came { return this.rest_next("Rest until morning", "morning"); }
        let boat = this.thing_named("boat", -1);
        if !has.call(this.told, "hello") { return this.to_thing(boat, "Say hello to Linnet at the boat", "page", 2.3); }
        if this.ended == "" {
            if !this.whales {
                let have = this.beach_lamps();
                if have < 3 {
                    let i = this.piece_at("lantern"); if i < 0 { i = this.piece_at("torchpost"); }
                    if i < 0 { let n = this.make_next("lantern", ["glowcap", "shell"], "Lantern " + (have + 1) + " of 3"); return n; }
                    if this.on_beach(this.x, this.z) && this.place == "isle" { return this.place_next(i, "Put lantern " + (have + 1) + " of 3 on the beach"); }
                    let n = this.to_thing(boat, "Bring the lantern to the beach", "lantern", 5.0); n.job = "walk"; return n;
                }
                if !has.call(this.done, "tune") {
                    let i = -1; for k in ["chime", "drum"] { if i < 0 { i = this.piece_at(k); } }
                    if i < 0 { return this.make_next("chime", ["shell", "vine"], "Whales love a tune. Make a chime"); }
                    if this.on_beach(this.x, this.z) && this.place == "isle" { return this.place_next(i, "Put it on the beach, where they'll hear it"); }
                    let n = this.to_thing(boat, "Bring the music to the beach", "chime", 5.0); n.job = "walk"; return n;
                }
                return this.rest_next("Rest until the whales come", "night");
            }
            return this.to_thing(boat, "Watch the whales with Linnet", "page", 2.3);
        }
        return this.to_thing(boat, "Sail to an island nobody has mapped", "boat", 2.3);
    }
    for n in 0..this.all_shards() {
        if has.call(this.shards, n) { continue; }
        let i = this.thing_named("shard", n);
        if i >= 0 { return this.to_thing(i, "Find piece " + (this.shards.len() + 1) + " of " + this.all_shards() + " of the lamp", "shard", 0.9); }
        i = this.thing_named("dig", n);
        if !has.call(this.tools, "digger") { return this.make_next("digger", ["shell", "wood"], "Make a digger"); }
        return this.to_thing(i, "Something's buried here", "digger", 0.9);
    }
    if !this.lit { if !this.has_flame() { return this.fetch("pepper", "The lamp needs a flame: find a pepper"); } return this.to_thing(this.thing_named("tower", -1), "Light this island's lamp", "lens", 2.1); }
    this.to_thing(this.thing_named("boat", -1), "Sail on, or go home", "boat", 2.3)
}
fn rest_next(says, till) {
    if this.place == "isle" { for c in this.camp { if piece_about(c.m.id) != () && (piece_about(c.m.id).rest ?? false) { return #{ says: says, icon: "bed", job: "use", rests: true, till: till, x: c.x, z: c.z, close: 1.5, cave: false }; } } }
    #{ says: says, icon: "bed", job: "rest", till: till, x: this.x, z: this.z, close: 1.0, cave: false }
}
fn place_next(i, says) { #{ says: says, icon: this.pieces[i].id, job: "place", piece: i, x: this.x, z: this.z, close: 1.0, cave: false } }
fn eat_next(k, says) { #{ says: says, icon: k, job: "eat", food: k, x: this.x, z: this.z, close: 1.0, cave: this.place == "cave" } }
fn piece_at(id) { for i in 0..this.pieces.len() { if this.pieces[i].id == id { return i; } } -1 }
fn any_rest(id) { for c in this.camp { if c.m.id == id { return true; } } false }
fn near_flat() { let i = this.seek("flat"); if i < 0 { this.thing_named("flat", -1) } else { i } }
fn on_beach(x, z) { z > 88.0 && x > 34.0 && x < 86.0 && land_high("isle", x, z) > high_tide() + 0.1 }
// (Linnet brought one)
fn beach_lamps() { let n = 1; for c in this.camp { if (c.m.id == "lantern" || c.m.id == "torchpost") && this.on_beach(c.x, c.z) { n += 1; } } min(n, 3) }
/* ---- Little stories, for whoever wants them ---- */

// Each that's going on, as #{ id, icon, says }
fn stories() {
    if this.isle > 0 || this.side == () { return []; }
    let all = [];
    if this.bottle_in() { all.push(#{ id: "moss", icon: "page", says: if this.moss == 0 { "A bottle washed up on the beach" } else { "A new letter from Moss is on the beach" } }); }
    if this.done.contains("hunt0") && !this.done.contains("hunt5") { all.push(#{ id: "hunt", icon: "digger", says: "Crumb's treasure hunt" }); }
    if this.told.contains("elder") && !this.done.contains("elders") { all.push(#{ id: "elders", icon: "elder", says: "Wake the stone sleepers: " + this.left_in("elders") + " to go" }); }
    if this.ended != "" && !this.told.contains("fly") { all.push(#{ id: "fly", icon: "boat", says: "Crumb is by the boat at night" }); }
    for k in this.friends { let w = content("folk")[k].wish; if w != () && !this.done.contains("wish " + k) { all.push(#{ id: "wish " + k, icon: if this.told.contains("wish " + k) { w } else { k }, says: if this.told.contains("wish " + k) { content("folk")[k].name + "'s wish: " + what_is(w).name.to_lower() } else { content("folk")[k].name + " has a wish" } }); } }
    all
}
fn side_next() {
    let id = this.side;
    if id == "moss" { return if this.bottle_in() { this.to_thing(this.thing_named("bottle", -1), "Read the new bottle", "page", 1.2) } else { () }; }
    if id == "hunt" { for h in 1..6 { if !this.done.contains("hunt" + h) { if !this.tools.contains("digger") { return this.make_next("digger", ["shell", "wood"], "Make a digger"); } return this.to_thing(this.group_at("hunt" + h), "Dig where clue " + h + " says", "digger", 0.9); } } return (); }
    if id == "elders" { return this.group_next("elders"); }
    if id == "fly" { if this.told.contains("fly") { return (); } if !this.evening() { return this.rest_next("Crumb comes at night. Rest until dusk", "dusk"); } let c = this.crumb_at(); return #{ says: "Fly with Crumb", icon: "boat", job: "walk", x: c[0], z: c[1], close: 2.2, cave: false }; }
    if id.starts_with("wish ") {
        let k = id.sub_string(5); let a = content("folk")[k]; if this.done.contains(id) { return (); }
        if this.camp.len() == 0 { let i = this.piece_at("campfire"); return if i >= 0 { this.place_next(i, "Put your campfire down again") } else { this.make_next("campfire", ["stone", "wood"], "Make a campfire") }; }
        if this.told.contains(id) && !this.any_rest(a.wish) {
            let i = this.piece_at(a.wish); if i >= 0 { return this.place_next(i, "Put it down for " + a.name); }
            for key in book_keys() { if content("recipes")[key] == a.wish { return this.make_next(a.wish, key.split("+"), what_is(a.wish).name + " for " + a.name); } }
        }
        for i in 0..this.friends.len() { if this.friends[i] == k { let p = this.friend_at(i); return #{ says: "Talk to " + a.name + " at camp", icon: k, job: "walk", talk: k, x: p[0], z: p[1], close: 1.5, cave: false }; } }
    }
    ()
}
// Where a friend is at camp: they all sit around the fire. (Always the same place, or finding a way there would begin again each frame)
fn friend_at(i) { let p = this.camp_spot(); let q = i * 1.05 + 2.2; let far = 2.7 + (i % 2) * 0.7; [p[0] + sin(q) * far, p[1] - 1.4 + cos(q) * far, q] }
fn home_near() { if this.isle > 0 || this.place != "isle" || this.camp.len() == 0 { return false; } let p = this.camp_spot(); distance(p[0], p[1], this.x, this.z) < 9.0 }
// First its wish, then what it says when the wish came true, and then this and that
fn talk_to(k) {
    let a = content("folk")[k]; let id = "wish " + k; this.fresh = true; sound("love");
    if a.wish != () && !this.done.contains(id) {
        if this.any_rest(a.wish) {
            this.done.push(id); if this.side == id { this.side = ""; } this.flash = 1.0;
            if content("tools")[a.gift] != () { if !this.tools.contains(a.gift) { this.tools.push(a.gift); } } else { for key in book_keys() { if content("recipes")[key] == a.gift { this.pieces.push(#{ id: a.gift, key: key, from: key.split("+") }); } } }
            this.tell_again("thanks_" + k); return;
        }
        if !this.told.contains(id) { this.told.push(id); this.side = id; this.tell_again("wish_" + k); return; }
    }
    let all = content("tale")["chat_" + k]; let n = this.chats[k] ?? 0; this.chats[k] = n + 1; this.say_lines(all[n % all.len()]);
}
// Moss writes from another island, one letter a day
fn bottle_in() { this.isle == 0 && (this.moss ?? 9) < 6 && this.days >= this.moss_day && this.pages.contains(0) }
fn read_bottle() {
    let n = this.moss; let page = 10 + n; let lines = [];
    if n > 0 { lines += content("tale")["page" + page + if this.answers[n - 1] == 0 { "a" } else { "b" }]; }
    lines += content("tale")["page" + page];
    this.moss += 1; this.moss_day = this.days + 1; this.pages.push(page); sound("page"); this.path = []; this.lead = false; if this.side == "moss" { this.side = ""; } this.fresh = true;
    if n == 5 { this.friends.push("moss"); this.flash = 1.0; sound("win"); lines += content("tale").moss; } else { this.mode = "asking"; }
    this.say_lines(lines);
}
fn crumb_at() { let t = this.things[this.thing_named("boat", -1)]; [t.x + 5.0, t.z - 5.0] }
fn lifted() { if this.power == "fly" { 99.0 } else if this.glide ?? false { this.y - 0.2 } else if this.power == "float" { this.sea_here() } else { -99.0 } }

// Making a friend: something it likes, then standing still near it
fn friend_next(k, says) {
    let a = content("folk")[k];
    if this.count(a.likes) == 0 { return this.fetch(a.likes, says + ". " + a.name + " likes " + a.many); }
    for i in 0..this.folk.len() { let f = this.folk[i]; if f.k == k {
        let far = distance(f.x, f.z, this.x, this.z);
        if this.place == "isle" && far < 6.5 { return #{ says: if far < 2.5 { "Give " + a.name + " " + about(a.likes).a } else { "Shh. Stand still, and " + a.name + " comes closer" }, icon: a.likes, job: "still", x: f.x, z: f.z, close: 5.8, cave: false }; }
        return #{ says: says + ". Bring " + about(a.likes).a, icon: k, job: "walk", x: f.x, z: f.z, close: 5.4, cave: false };
    } }
    ()
}
fn can_float_to(g) { this.search("isle", [this.x, this.z], [g.x, g.z], #{ size: 0.42, climb: 0.9, floats: this.sea, near: g.close, avoid: [], links: isle_links(this.things) }, "float").len() > 0 }
// Over the sea to where there's no walking, on Barge's back
fn by_sea(g) {
    if this.place != "isle" { return (); }
    let from = -1; let to = -1; let least = 99999.0; let n = 0; let ends = (); let here = -1;
    for i in 0..this.things.len() {
        let t = this.things[i]; if t.k != "landing" { continue; }
        if to < 0 && this.search("isle", [t.x, t.z], [g.x, g.z], #{ size: 0.42, climb: 0.9, least: -0.8, near: g.close, avoid: [], links: isle_links(this.things) }, "shore").len() > 0 { to = n; ends = t; }
        let d = distance(t.x, t.z, this.x, this.z); if d < least && this.find_way(t.x, t.z, 1.6, false, true).len() > 0 { least = d; from = i; here = n; }
        n += 1;
    }
    if to == here && to >= 0 { return (); }
    if to < 0 { if g.x < 1.0 || !this.can_float_to(g) { return (); } }
    if to < 0 || from < 0 || !this.friends.contains("turtle") {
        let f = if to < 0 { () } else { this.friend_next("turtle", "Barge knows the way") }; let way = if f == () { [] } else { this.find_way(f.x, f.z, f.close, false, true) };
        if f != () && (f.job == "still" || way.len() > 0) { return if f.job == "still" { f } else { this.gate_on(way, f) }; }
        // (Floating does it too, for whoever got somewhere with no turtle)
        if this.count("plum") > 0 { return this.eat_next("plum", "Eat a float plum, and cross the sea"); }
        for i in 0..this.things.len() { let t = this.things[i]; if t.k == "plum" && !(t.cave ?? false) && this.find_way(t.x, t.z, 0.55, true, true).len() > 0 { let p = this.to_thing(i, "Find a float plum to cross the sea", "plum", 0.55); p.job = "walk"; return p; } }
        return ();
    }
    let p = this.to_thing(from, "Ride with Barge", "turtle", 2.0); p.to = to; p.says = "Ride with Barge to " + ends.name; p
}
// The goal, or what's in the way of it: a cave to go through, a sea to cross, or a gate and what opens it
fn next_thing() {
    this.shut = this.gates_shut(); let g = this.goal_now();
    // (What a gate further on needs is kept in mind, on the way to where that is)
    if this.wants != () { if g == () || this.wants[1] != g.icon + g.says || (this.things[this.wants[0]].open ?? false) || (g.cave ?? false) == (this.place == "cave") && this.find_way(g.x, g.z, g.close, true, true).len() > 0 { this.wants = (); } else { let i = this.wants[0]; let n = this.past_gate(i, ()); if n != () && n.at != i { return this.on_the_way(n, 1); } this.wants = (); } }
    this.heading = if g == () { "" } else { g.icon + g.says };
    this.on_the_way(g, 0)
}
fn on_the_way(g, deep) {
    if g == () || deep > 5 || (g.job != "walk" && g.job != "use") { return g; }
    if g.cave != (this.place == "cave") {
        if g.cave && !this.has_light() && !this.told.contains("cave") { return this.on_the_way(this.make_next("torch", ["cloth", "wood"], "It's dark in the cave. Make a torch"), deep + 1); }
        let d = this.by_door(g); return if d == () || d.at == g.at { g } else { this.on_the_way(d, deep + 1) };
    }
    if this.find_way(g.x, g.z, g.close, true, true).len() > 0 { return g; }
    let way = this.find_way(g.x, g.z, g.close, false, true);
    if way.len() == 0 {
        if this.place == "cave" { return g; }
        let o = this.by_sea(g); if o == () { o = this.by_door(g); }
        return if o == () || o.at == g.at { g } else { this.on_the_way(o, deep + 1) };
    }
    let o = this.gate_on(way, g);
    if o == () || o.at == g.at { g } else { this.on_the_way(o, deep + 1) }
}
fn gate_on(way, g) {
    // The first gate the way goes through
    let at = [this.x, this.z]; let cave = this.place == "cave"; let gates = [];
    for i in 0..this.things.len() { let t = this.things[i]; if t.r != () && !(t.open ?? false) && (t.cave ?? false) == cave { gates.push([t.x, t.z, t.r + 0.44, i]); } }
    for p in way {
        let dx = p[0] - at[0]; let dz = p[1] - at[1]; let long = max(dx * dx + dz * dz, 0.0001); let first = 2.0; let i = -1;
        for o in gates { let q = limit(((o[0] - at[0]) * dx + (o[1] - at[1]) * dz) / long, 0.0, 1.0); if q < first && distance(o[0], o[1], at[0] + dx * q, at[1] + dz * q) < o[2] { first = q; i = o[3]; } }
        if i >= 0 { return this.past_gate(i, g); }
        at = [p[0], p[1]];
        if p.len() > 2 { let c = this.crack_at(p[2]); if this.things[c].k == "climb" && this.power != "grip" || this.things[c].lock != () && !(this.things[c].open ?? false) { return this.past_gate(c, g); } let l = this.links(false)[p[2]]; at = [l[2], l[3]]; }
    }
    g
}
// What a gate, a flower, a lamp, or anything else needs before it's done
fn past_gate(i, g) { let n = this.to_pass(i, g); if n != () && n.at != i && (this.things[i].lock == () || this.things[i].open ?? false) { this.wants = [i, this.heading]; } n }
fn to_pass(i, g) {
    let t = this.things[i];
    if t.lock != () && !this.done.contains(t.lock) { return this.group_next(t.lock); }
    switch t.k {
        "fire" => { if this.water > 0 { return this.to_thing(i, "Splash the fire", "drop", t.r + 1.1); } this.water_next("Fire ahead! Soak up some water") }
        "bud" => { if this.water > 0 { return this.to_thing(i, "Water Linnet's moonflowers: " + this.left_in(t.g) + " to go", "bud", 1.3); } this.water_next("The moonflowers are thirsty. Soak up some water") }
        "brazier" => { if this.has_flame() { return this.to_thing(i, "Light the fire bowls: " + this.left_in(t.g) + " to go", "torch", 1.4); } this.fetch("pepper", "A fire bowl needs a flame: find a pepper") }
        "ice" => { if this.has_flame() { return this.to_thing(i, "Melt the ice", "pepper", t.r + 1.1); } this.fetch("pepper", "Something hot would melt the ice") }
        "bramble" => { if this.tools.contains("chopper") { return this.to_thing(i, "Cut the brambles", "chopper", t.r + 1.1); } this.make_next("chopper", ["stone", "vine", "wood"], "Make a chopper") }
        "sing" => { if this.tools.contains("flute") { return this.to_thing(i, "Play to the singing crystals", "flute", t.r + 1.1); } this.make_next("flute", ["feather", "shell"], "Make a flute") }
        "mend" => { let lacks = this.ready_for(t.needs); if lacks == "" { return this.to_thing(i, "Mend the " + t.what, t.needs[0], (t.r ?? 0.3) + 1.1); } let n = this.fetch(lacks, "Mend the " + t.what + ": find " + about(lacks).a); if n != () { n.parts = t.needs; } n }
        "climb" => { if this.power == "grip" { return this.to_thing(i, "Climb the tall rock", "mint", 1.2); } if this.count("mint") > 0 { return this.eat_next("mint", "Eat some mint, and you'll stick to the cliff"); } this.fetch("mint", "Cliff mint makes you sticky. Find some") }
        "elder" => {
            let says = "Wake the stone sleepers";
            switch t.want {
                "water" => { if this.water > 0 { return this.to_thing(i, "Splash it awake", "drop", 1.6); } this.water_next(says + ". Soak up water") }
                "flame" => { if this.has_flame() { return this.to_thing(i, "Warm it up", "torch", 1.6); } this.fetch("pepper", says + ". Find a hot pepper") }
                "glow" => { if this.power == "glow" { return this.to_thing(i, "Show it your light", "glowcap", 1.6); } if this.count("glowcap") > 0 { return this.eat_next("glowcap", "Eat a glowcap, and shine"); } this.fetch("glowcap", says + ". Find a glowcap") }
                "tune" => { if this.tools.contains("flute") { return this.to_thing(i, "Play it a tune", "flute", 1.6); } this.make_next("flute", ["feather", "shell"], says + ". Make a flute") }
                _ => { if this.dish() != "" { return this.to_thing(i, "Bring it some soup", this.dish(), 1.6); } this.make_next("mash", ["coco", "fruit"], says + ". Cook something") }
            }
        }
        "kid" => this.to_thing(i, "Find Plip's little ones: " + this.left_in(t.g) + " to go", "frog", 1.1),
        _ => g
    }
}
fn water_next(says) { let w = this.seek("spring"); this.to_thing(w, says, "drop", 1.7 + (this.things[w].wide ?? 0.0)) }
fn dish() { for k in ["mash", "stew", "glowsoup", "mintroll", "fluff"] { if this.count(k) > 0 { return k; } } "" }
fn left_in(g) { let n = 0; for t in this.things { if t.g == g && !(t.open ?? false) { n += 1; } } n }
fn group_at(g) { let best = -1; let least = 99999.0; for i in 0..this.things.len() { let t = this.things[i]; if t.g != g || (t.open ?? false) { continue; } let d = distance(t.x, t.z, this.x, this.z); if d < least { least = d; best = i; } } best }
fn group_next(g) {
    let i = this.group_at(g); if i < 0 { return (); }
    // (It keeps to the one it's on the way to, as another may look closer from inside the cave, unless one is right here)
    let old = this.goes ?? -1; let t = this.things[i];
    if old >= 0 && old < this.things.len() && this.things[old].g == g && !(this.things[old].open ?? false) && ((t.cave ?? false) != (this.place == "cave") || distance(t.x, t.z, this.x, this.z) > 8.0) { i = old; }
    this.goes = i; this.past_gate(i, ())
}
// Something's done. When it was the last of its kind, what waited for that opens, or can be seen
fn did(i) {
    this.things[i].open = true; this.near = -1; this.fresh = true;
    let g = this.things[i].g; if g != () && this.left_in(g) == 0 { this.group_done(g); }
    this.shut = this.gates_shut();
}
fn group_done(g) {
    if this.done.contains(g) { return; }
    this.done.push(g); this.fresh = true;
    for i in 0..this.things.len() { let t = this.things[i]; if t.lock == g && t.k != "tower" { this.things[i].open = true; } if t.after == g { this.things[i].after = (); } }
    this.shut = this.gates_shut(); sound("star"); this.flash = 1.0;
    this.tell("done_" + g);
}
fn has_light() { this.tools.contains("torch") || this.power == "glow" || this.power == "fire" || this.friends.contains("moth") }

// Through the cave: in at the door that can be reached, and out at the one closest to where it's going
fn by_door(g) {
    let cave = this.place == "cave"; let best = (); let least = 99999.0;
    for i in 0..this.things.len() {
        let t = this.things[i];
        if t.k != "door" || (t.cave ?? false) != cave { continue; }
        if !cave { if this.find_way(t.x, t.z, 1.4, false, true).len() == 0 { continue; } let d = distance(t.x, t.z, this.x, this.z); if d < least { least = d; best = i; } }
        else {
            // (From where it comes out, is there a way?)
            let way = this.search("isle", [t.to[0], t.to[1]], [g.x, g.z], #{ size: 0.42, climb: 0.9, least: -0.8, near: g.close, avoid: [], links: isle_links(this.things) }, "out");
            if way.len() > 0 { let d = 0.0; let at = t.to; for p in way { d += distance(at[0], at[1], p[0], p[1]); at = p; } if d < least { least = d; best = i; } }
        }
    }
    // (Out of the cave first, for what's over the sea)
    if best == () && cave { for i in 0..this.things.len() { let t = this.things[i]; if t.k == "door" && (t.cave ?? false) { best = i; break; } } }
    // (From another island, the cave's own door is the first place to get to)
    if best == () && !cave { for i in 0..this.things.len() { let t = this.things[i]; if t.k == "door" && !(t.cave ?? false) { return this.to_thing(i, "A way through the cave", g.icon, 1.3); } } }
    if best == () { return g; }
    let n = this.to_thing(best, if g.cave || cave { g.says } else { "A way through the cave" }, g.icon, 1.3);
    if !cave || g.cave != cave { let way = this.find_way(n.x, n.z, n.close, true, true); if way.len() == 0 { way = this.find_way(n.x, n.z, n.close, false, true); return this.gate_on(way, n); } }
    n
}
fn isle_links(things) { let all = []; for t in things { if t.k == "climb" { all.push([t.x, t.z, t.to[0], t.to[1]]); } } for t in things { if t.k == "crack" && !(t.cave ?? false) { all.push([t.x, t.z, t.to[0], t.to[1]]); } } all }

fn do_job(n) {
    switch n.job { "still" => { let d = this.deed(); if d != () && d.id == "give" { this.act(); } else { this.say_so("Shh. Stand still a moment"); } } "eat" => { this.eat(n.food); } "place" => { this.hold = this.pieces[n.piece]; this.pieces.remove(n.piece); this.spin = 0.0; this.mode = "put"; this.fresh = true; sound("tap"); } "put" => { this.put_down(); } "rest" => { this.sleep(); } _ => {} }
}

/* ---- Using what's near ---- */

// What the big button does now, as #{ id, says, sign, at }
fn deed() {
    if this.mode == "put" { return #{ id: "put", says: "Put here", sign: "check" }; }
    if this.squeeze != () || this.drift != () { return (); }
    if this.power == "fly" { return #{ id: "down", says: "Land", sign: "arrow" }; }
    if this.near >= 0 {
        let t = this.things[this.near];
        let d = this.deed_for(t); if d != () { d.at = this.near; return d; }
    }
    if this.place == "isle" {
        for i in 0..this.folk.len() { let f = this.folk[i]; if this.friends.contains(f.k) || distance(f.x, f.z, this.x, this.z) > 2.5 || !this.about_now(f.k) { continue; } let likes = content("folk")[f.k].likes; if this.count(likes) > 0 { return #{ id: "give", says: "Give " + about(likes).name.to_lower(), sign: "heart", at: i }; } }
    }
    if this.isle == 0 && this.place == "isle" && this.side != () {
        if this.ended != "" && this.evening() { let c = this.crumb_at(); if distance(c[0], c[1], this.x, this.z) < 3.4 { return #{ id: "fly", says: "Fly!", sign: "star" }; } }
    }
    // Whatever's closest at camp: somewhere to rest, something that does something, or a friend
    if this.place == "isle" {
        let best = (); let least = 1.9;
        for i in 0..this.camp.len() {
            let c = this.camp[i]; let d = distance(c.x, c.z, this.x, this.z); if d >= least { continue; }
            let a = piece_about(c.m.id); if a == () { continue; }
            if a.rest ?? false { least = d; best = #{ id: "rest", says: "Rest", sign: "moon", at: i }; }
            else if a.does != () && d < 1.7 && (a.does != "water" || this.water < this.most_water()) { least = d; best = #{ id: "does", says: switch a.does { "weather" => "Ring it", "hours" => "Turn it", "music" => "Play", _ => "Soak" }, sign: if a.does == "water" { "drop" } else if a.does == "hours" { "sun" } else { "star" }, at: i }; }
        }
        if this.side != () && this.home_near() { for i in 0..this.friends.len() { let p = this.friend_at(i); let d = distance(p[0], p[1], this.x, this.z); if d < least { least = d; best = #{ id: "talk", says: "Talk", sign: "heart", at: i }; } } }
        if best != () { return best; }
    }
    if this.water < this.most_water() && (this.y < this.sea_here() - 0.04 || this.raining()) { return #{ id: "soak", says: "Soak", sign: "drop" }; }
    if this.water > 0 { return #{ id: "splash", says: "Splash", sign: "drop" }; }
    ()
}
fn deed_for(t) {
    switch t.k {
        "flat" => #{ id: "make", says: "Make", sign: "star" },
        "page" => #{ id: "read", says: "Read", sign: "leaf" },
        "elder" => if t.open ?? false { () } else { #{ id: "wake", says: switch t.want { "water" => "Splash", "flame" => "Warm it", "glow" => "Shine", "tune" => "Play", _ => "Feed it" }, sign: switch t.want { "water" => "drop", "flame" => "sun", "glow" => "star", "tune" => "star", _ => "heart" } } },
        "bottle" => if this.bottle_in() { #{ id: "bottle", says: "Read", sign: "leaf" } } else { () },
        "bud" => #{ id: "douse", says: "Water it", sign: "drop" },
        "brazier" => #{ id: "melt", says: "Light it", sign: "sun" },
        "kid" => #{ id: "kid", says: "Go home!", sign: "heart" },
        "mend" => #{ id: "mend", says: "Mend it", sign: "star" },
        "dig" => #{ id: "dig", says: "Dig", sign: "arrow" },
        "shard" => #{ id: "take", says: "Take", sign: "gem" },
        "fire" => #{ id: "douse", says: "Splash", sign: "drop" },
        "ice" => #{ id: "melt", says: "Melt", sign: "sun" },
        "bramble" => #{ id: "cut", says: "Cut", sign: "leaf" },
        "sing" => #{ id: "play", says: "Play", sign: "star" },
        "hut" => if this.pages.contains(t.n) { () } else { #{ id: "unlock", says: "Open", sign: "heart" } },
        "climb" => #{ id: "climb", says: "Climb", sign: "petal" },
        "crack" => #{ id: "squeeze", says: "Squeeze", sign: "petal" },
        "door" => #{ id: "door", says: if t.cave ?? false { "Go out" } else { "Go in" }, sign: "arrow" },
        "spring" => if this.water < this.most_water() { #{ id: "soak", says: "Soak", sign: "drop" } } else { () },
        "tower" => if this.lit { () } else { #{ id: "light", says: "Light it", sign: "sun" } },
        "boat" => if this.isle == 0 && !this.came { () } else { #{ id: "boat", says: if this.isle == 0 && this.whales && this.ended == "" { "Watch" } else if this.isle == 0 && this.ended == "" { "Say hello" } else { "Sail" }, sign: "arrow" } },
        "landing" => if this.friends.contains("turtle") { #{ id: "ride", says: "Ride", sign: "shield" } } else { () },
        _ => ()
    }
}
fn act() {
    let d = this.deed();
    if d == () { return false; }
    this.still = 0.0;
    let i = d.at ?? -1;
    switch d.id {
        "put" => { this.put_down(); }
        "make" => { if this.isle == 0 && this.shards.len() == 10 && !this.tools.contains("lens") { this.tools.push("lens"); this.fresh = true; sound("star"); this.flash = 1.0; this.tell("lens"); return true; } this.mode = "stone"; this.slab = []; this.show = (); this.path = []; this.lead = false; sound("tap"); }
        "read" => { this.read(i); }
        "dig" => {
            let t = this.things[i];
            if !this.tools.contains("digger") { sound("no"); this.say_so("Paws of goo are too soft. Try a shell and some wood"); return true; }
            sound("dig"); this.did(i); this.flash = 0.6;
            if t.holds == "hat" { this.tools.push("hat"); this.hat = "hat"; } else if t.holds == "page" { this.read(i); } else if t.holds == "shard" { this.take_shard(t.n); } else if about(t.holds) != () { this.gain(t.holds, 2); this.gained(t.holds, 2); }
        }
        "take" => { this.did(i); this.take_shard(this.things[i].n); }
        "douse" => { if this.water < 1 { sound("no"); this.say_so("Soak up some water first"); } else { this.water -= 1; sound("splash"); this.say_so(if this.things[i].k == "bud" { "It opens up, and glows" } else { "Psssh!" }); this.did(i); } }
        "melt" => {
            let t = this.things[i];
            if t.lock != () && !this.done.contains(t.lock) { sound("no"); this.say_so("Far too thick. Three fire bowls stand around it"); return true; }
            if !this.has_flame() { sound("no"); this.say_so(if t.k == "ice" { "Something hot would melt it" } else { "It needs a flame. A pepper would do" }); } else { this.flame(); sound(if t.k == "ice" { "splash" } else { "make" }); this.say_so(if t.k == "ice" { "Drip, drip, gone" } else { "Whoosh!" }); this.did(i); }
        }
        "wake" => {
            let t = this.things[i]; if !this.told.contains("elder") { this.told.push("elder"); }
            let can = switch t.want { "water" => this.water > 0, "flame" => this.has_flame(), "glow" => this.power == "glow", "tune" => this.tools.contains("flute"), _ => this.dish() != "" };
            if !can { sound("no"); this.say_so("Zzz... " + switch t.want { "water" => "its dream is dry and dusty", "flame" => "it shivers", "glow" => "it wants a night light that walks", "tune" => "it hums, and stops, and hums", _ => "its stomach rumbles" }); return true; }
            switch t.want { "water" => { this.water -= 1; sound("splash"); } "flame" => { this.flame(); sound("make"); } "tune" => { sound("flute"); } "dish" => { this.lose(this.dish(), 1); sound("eat"); } _ => { sound("star"); } }
            this.did(i); let lines = content("tale")["elder" + t.n]; if this.done.contains("elders") { if !this.tools.contains("crown") { this.tools.push("crown"); } lines = lines.map(|l| l) + content("tale").done_elders; } this.hush(); this.say_lines(lines);
        }
        "bottle" => { this.read_bottle(); }
        "talk" => { this.talk_to(this.friends[i]); }
        "fly" => { this.power = "fly"; this.left = 60.0; sound("sail"); this.tell("fly"); }
        "down" => { this.power = ""; this.left = 0.0; sound("put"); }
        "does" => { switch piece_about(this.camp[i].m.id).does {
            "weather" => { this.wet = !this.raining(); this.wet_till = this.time + 100.0; sound("star"); this.say_so(if this.wet { "Ding! Here comes the rain" } else { "Ding! The clouds roll up and go" }); }
            "hours" => { this.path = []; this.lead = false; this.after = if this.day > 0.6 || this.day < 0.02 { "morning" } else { "dusk" }; this.mode = "sleep"; this.fade = 0.0; sound("sleep"); }
            "music" => { this.dance = this.time + 8.0; sound("flute"); this.say_so("Everybody dances!"); }
            _ => { this.water = this.most_water(); sound("soak"); }
        } }
        "kid" => { sound("love"); this.say_so("Off it hops, home to Plip"); this.did(i); }
        "mend" => { let t = this.things[i]; let lacks = this.ready_for(t.needs); if lacks != "" { sound("no"); this.say_so("The " + t.what + " is broken. Find " + about(lacks).a); } else { for p in t.needs { this.lose(p, 1); } sound("make"); this.say_so("Good as new. Nearly"); this.did(i); } }
        "cut" => { if !this.tools.contains("chopper") { sound("no"); this.say_so("Ouch! It needs a chopper: wood, stone, and vine"); } else { this.gain("vine", 1); this.gain("wood", 1); sound("cut"); this.did(i); } }
        "play" => { if !this.tools.contains("flute") { sound("no"); this.say_so("They hum, and wait. A flute might do it"); } else { sound("flute"); this.say_so("They sing back, and sink into the floor"); this.did(i); } }
        "unlock" => { if !this.tools.contains("key") { sound("no"); this.say_so(if this.pages.contains(1) { "Locked. Clack the crab has the key" } else { "Locked. Who has the key?" }); } else { sound("door"); this.read(i); } }
        "climb" => { if this.power != "grip" { sound("no"); this.say_so("Too slippery. Something minty would help"); } else { this.squeeze_in(i); } }
        "squeeze" => { this.squeeze_in(i); }
        "door" => { this.go_through(i); }
        "soak" => { this.water = this.most_water(); sound("soak"); this.flash = 0.7; if !this.told.contains("soak") { this.told.push("soak"); this.say_so("Full of water! Splash it on a fire"); } }
        "splash" => { this.water -= 1; sound("splash"); this.flash = 0.4; for k in 0..this.camp.len() { let c = this.camp[k]; if c.m.id == "pot" && distance(c.x, c.z, this.x, this.z) < 3.0 { this.camp[k].ripe = 0.0; } } }
        "rest" => { this.sleep(); }
        "give" => { this.befriend(i); }
        "light" => { this.light_up(); }
        "boat" => { if this.isle == 0 && this.ended == "" { if !this.told.contains("hello") { this.tell("hello"); } else if this.whales { this.tell_again("choose"); this.mode = "choose"; } else { this.tell_again("wait"); } } else { this.mode = "sail"; sound("tap"); } this.path = []; this.lead = false; }
        "ride" => { this.mode = "ride"; sound("tap"); }
        _ => {}
    }
    this.fresh = true;
    true
}
fn read(i) {
    let n = this.things[i].n;
    if !this.pages.contains(n) { this.pages.push(n); sound("page"); }
    if this.things[i].g != () && !(this.things[i].open ?? false) { this.did(i); }
    this.tell_again("page" + n); this.fresh = true; this.path = []; this.lead = false;
}
fn all_shards() { this.info.pieces }
fn take_shard(n) { if !this.shards.contains(n) { this.shards.push(n); } sound("star"); this.flash = 1.0; this.say_so("A piece of the lens! " + this.shards.len() + " of " + this.all_shards()); if this.isle == 0 { this.tell("shard" + n); } }
fn squeeze_in(i) {
    let t = this.things[i];
    if t.lock != () && !(t.open ?? false) { sound("no"); this.say_so("A big sleepy flower fills the crack"); return; }
    if t.k == "climb" { this.squeeze = #{ from: [this.x, this.z], to: [t.to[0], t.to[1]], t: 0.0, up: true }; sound("squeeze"); return; }
    if this.water > 0 { this.water = 0; this.say_so("Too full to fit. Out goes the water"); }
    this.squeeze = #{ from: [this.x, this.z], to: [t.to[0], t.to[1]], t: 0.0 }; sound("squeeze");
}
fn go_through(i) {
    let t = this.things[i];
    if !(t.cave ?? false) && !this.has_light() && !this.told.contains("cave") { sound("no"); this.say_so("Far too dark. Some cloth on a stick would make a torch"); return; }
    this.place = if t.cave ?? false { "isle" } else { "cave" };
    this.x = t.to[0]; this.z = t.to[1]; this.y = this.high(this.x, this.z); this.near = -1; this.close = []; this.tick = 0.0; this.fade = 1.0; this.shut = this.gates_shut(); this.fresh = true; sound("squeeze");
    this.yaw = 0.0; this.yaw_to = 0.0;
    if this.place == "cave" { this.tell("cave"); }
}
fn light_up() {
    if this.isle == 0 && !this.done.contains("stairs") { sound("no"); this.say_so("The stairs are broken. Mend them first"); return; }
    if this.isle == 0 && !this.tools.contains("lens") { sound("no"); this.say_so(if this.shards.len() == 10 { "Put the lens together on a flat stone first" } else { "It's dark, and its big lens is gone" }); return; }
    if this.isle > 0 && this.shards.len() < this.all_shards() { sound("no"); this.say_so(named("It needs all its pieces. You have " + this.shards.len() + " of " + this.all_shards())); return; }
    if !this.has_flame() { sound("no"); this.say_so("It needs a flame. A pepper would do"); return; }
    this.flame(); this.lit = true; this.fresh = true; this.flash = 1.0; sound("win");
    if this.isle == 0 { this.home_lit = true; this.tell("lit"); } else { this.best = max(this.best, this.isle); this.won += 1; fireworks(["gold", "hero", "leaf"], 0.5); this.say_so(this.info.name + " shines again!"); }
}
fn befriend(i) {
    let f = this.folk[i]; let a = content("folk")[f.k];
    this.lose(a.likes, 1); this.folk[i].trust += 1; sound("love");
    let at = this.folk[i].trust;
    if at >= 2 { this.friends.push(f.k); this.tell_again(f.k); this.flash = 1.0; if this.isle == 0 { if f.k == "crab" { this.tools.push("key"); } if f.k == "moth" { this.group_done("lull"); } } } else { this.say_so(a.name + " liked that. One more?"); }
}
fn gained(k, n) { this.say_so("+" + n + " " + about(k).name.to_lower()); }

/* ---- Each moment ---- */

fn raining() { if this.place == "cave" { return false; } if (this.wet_till ?? 0.0) > this.time { return this.wet; } let n = (this.time / 38.0).to_int(); n > 3 && rnd(n, 3) < 0.2 }
fn hush() { this.talk = []; this.said = 0; if this.mode == "choose" { this.mode = "ending"; } if this.mode == "asking" { this.mode = "reply"; } }

fn on_frame(seconds) {
    let dt = min(seconds, 0.1);
    if this.talking() && this.mode != "sleep" { this.fade = max(this.fade - dt * 1.6, 0.0); }
    if this.talk_frame(seconds) { return true; }
    this.ground();
    if this.side == () { this.more_to_know(); }
    this.note_frame(dt);
    if this.shut == () { this.shut = this.gates_shut(); }
    this.fade = max(this.fade - dt * 1.6, if this.mode == "sleep" { this.fade } else { 0.0 });
    this.flash = max(this.flash - dt * 1.6, 0.0); this.look = max(this.look - dt * 4.0, 0.0);
    if this.mode == "sleep" { this.fade += dt * 0.8; if this.fade >= 1.0 { this.woke(); } return true; }
    if this.mode != "walk" && this.mode != "put" { this.tick += dt; return true; }
    this.on_with(dt);
    if this.left > 0.0 { this.left -= dt; if this.left <= 0.0 { this.left = 0.0; this.power = ""; this.say_so("Back to blue"); } }
    this.fed = max(this.fed - dt / 420.0, 0.0); this.rest = max(this.rest - dt / 700.0, 0.0);
    this.yaw = turned(this.yaw, this.yaw_to, dt * 4.0);
    if this.squeeze != () {
        let q = this.squeeze; let climbs = q.up ?? false; this.squeeze.t += dt * if climbs { 0.45 } else { 1.1 }; let p = min(this.squeeze.t, 1.0); if climbs { this.look = 1.0; }
        this.x = q.from[0] + (q.to[0] - q.from[0]) * p; this.z = q.from[1] + (q.to[1] - q.from[1]) * p;
        this.face = atan(q.to[0] - q.from[0], q.to[1] - q.from[1]); this.y = this.high(this.x, this.z);
        if p >= 1.0 { this.squeeze = (); this.y = this.high(this.x, this.z); this.fresh = true; if this.lead { this.lead_on(); } }
        return true;
    }
    if this.drift != () { this.drift_on(dt); return true; }
    this.step_on(dt);
    // Too tired in the dark, far from a fire: you nod off, and wake at camp
    if this.power != "fly" && this.dark_now() && this.rest < 0.06 && !this.by_fire() { this.after = "carried"; this.mode = "sleep"; this.fade = 0.0; return true; }
    this.tick -= dt;
    if this.tick <= 0.0 { this.tick = 0.25; this.look_about(); }
    this.pick_up();
    this.folk_step(dt);
    this.think -= dt;
    if this.asks != () { this.think_on(); return true; }
    if this.fresh && this.think <= 0.0 && !this.lead { this.ask("look"); }
    if this.lead && this.path.len() == 0 && this.squeeze == () { this.arrived(); }
    true
}
// Got to where it was led: it does what's to be done there, when that's only one thing
fn arrived() { this.path = []; this.ask("arrive"); }
fn got_there(n) {
    this.lead = false;
    if n == () { return; }
    if distance(this.x, this.z, n.x, n.z) > n.close + 0.9 || n.cave != (this.place == "cave") { return; }
    if n.rests ?? false { this.sleep(); return; }
    if n.talk != () { this.talk_to(n.talk); return; }
    if n.job == "use" { this.look_about(); if this.near >= 0 && this.things[this.near].k != this.things[n.at].k { this.near = n.at; } if this.deed() != () { this.act(); if this.mode == "stone" && n.parts != () { this.slab = n.parts; } } }
}
// Which things are around, and which one is within reach
fn look_about() {
    let cave = this.place == "cave"; let all = []; let best = -1; let least = 99.0;
    for i in 0..this.things.len() {
        let t = this.things[i];
        if (t.cave ?? false) != cave || abs(t.x - this.x) > 26.0 || abs(t.z - this.z) > 30.0 { continue; }
        all.push(i);
        if t.k == "elder" && !this.told.contains("elder") && distance(t.x, t.z, this.x, this.z) < 4.5 && !this.lead { this.tell("elder"); }
        if (t.open ?? false) && t.k != "crack" || t.after != () { continue; }
        let d = distance(t.x, t.z, this.x, this.z) - (t.r ?? t.wide ?? 0.0);
        let reach = switch t.k { "hut" => 3.4, "climb" => 1.8, "tower" | "boat" | "landing" => 2.7, "flat" | "door" | "spring" | "elder" => 2.1, "crack" => 1.4, _ => 1.6 };
        if d < reach && d < least && this.deed_for(t) != () { least = d; best = i; }
    }
    this.close = all; this.near = best;
}
fn pick_up() {
    if this.power == "fly" { return; }
    for i in this.close {
        let t = this.things[i];
        if t.back > this.time || abs(t.x - this.x) > 0.95 || abs(t.z - this.z) > 0.95 || about(t.k) == () { continue; }
        this.things[i].back = this.time + 75.0;
        this.gain(t.k, 1); this.gained(t.k, 1); sound("pick"); this.fresh = true;
    }
    if this.place == "isle" { for i in 0..this.camp.len() { let c = this.camp[i]; if c.m.id == "pot" && c.ripe <= this.time && distance(c.x, c.z, this.x, this.z) < 1.2 { this.camp[i].ripe = this.time + 120.0; this.gain(c.m.grows, 2); this.gained(c.m.grows, 2); sound("pick"); } } }
}
// Shy folk run from anybody in a hurry, and come close to whoever stands still with something they like
fn about_now(k) { k != "moth" || this.isle > 0 || this.evening() }
fn folk_step(dt) {
    if this.place != "isle" { return; }
    this.still = if this.pace > 0.4 { 0.0 } else { this.still + dt };
    for i in 0..this.folk.len() {
        let f = this.folk[i];
        if this.friends.contains(f.k) || abs(f.x - this.x) > 24.0 || abs(f.z - this.z) > 24.0 || !this.about_now(f.k) { continue; }
        let far = distance(f.x, f.z, this.x, this.z);
        let likes = this.count(content("folk")[f.k].likes) > 0;
        let speed = 0.0; let tx = f.x; let tz = f.z;
        if far < 4.2 && this.pace > 3.0 && !this.tools.contains("flute") && f.run <= 0.0 { this.folk[i].run = 1.1; if this.flash < 0.1 { this.say_so("Slowly... or stand still a moment"); } }
        if f.run > 0.0 { this.folk[i].run -= dt; speed = 4.0; tx = f.x + (f.x - this.x) / max(far, 0.1) * 3.0; tz = f.z + (f.z - this.z) / max(far, 0.1) * 3.0; if distance(tx, tz, f.hx, f.hz) > 7.0 { tx = f.hx; tz = f.hz; } }
        else if likes && this.still > 0.7 && far < 8.0 && far > 1.5 { speed = 1.9; tx = this.x; tz = this.z; }
        else if distance(f.x, f.z, f.hx, f.hz) > 0.6 && far > 8.0 { speed = 1.5; tx = f.hx; tz = f.hz; }
        if speed > 0.0 { let d = max(distance(tx, tz, f.x, f.z), 0.1); let to = land_walk("isle", f.x, f.z, (tx - f.x) / d * speed * dt, (tz - f.z) / d * speed * dt, #{ size: 0.35, climb: 1.4, least: 0.3 }); this.folk[i].x = to[0]; this.folk[i].z = to[1]; this.folk[i].face = turned(f.face, atan(tx - f.x, tz - f.z), dt * 9.0); }
        else { this.folk[i].face = turned(f.face, atan(this.x - f.x, this.z - f.z), dt * 4.0); }
        this.folk[i].y = land_high("isle", this.folk[i].x, this.folk[i].z);
    }
}

fn finished() { false }
fn status() { "" }

/* ---- A demo ---- */

// Well under way: at a camp with friends on the first island, or ashore on an island made later. It begins by making
// something and putting it down, then does what's next
fn watch_start() {
    this.hush();
    let home = random(2) == 0;
    this.tools = ["torch", "flute", "digger", "chopper", "jug"];
    this.told = ["start", "camp", "cave", "soak"]; this.pages = [0, 1, 2]; this.made = 9; this.ate = true; this.slept = true; this.moved = 9.0; this.day = 0.3;
    this.bag = #{ wood: 6, stone: 4, leaf: 4, vine: 4, shell: 3, fruit: 2 };
    if home {
        this.friends = ["crab", "frog", "moth", "goat", "turtle"]; this.shards = [0, 7];
        for c in [["campfire", 60.4, 88.2, 0], ["tent", 57.2, 87.4, 30], ["hammock", 64.2, 86.6, -14], ["lantern", 58.6, 90.6, 0], ["flag", 62.6, 85.6, 0], ["chime", 56.6, 91.6, 20]] {
            this.camp.push(#{ m: #{ id: c[0], key: "a", from: [] }, x: c[1], z: c[2], y: land_high("isle", c[1], c[2]), turn: c[3], ripe: 0.0 });
        }
        this.x = 60.0; this.z = 91.0; this.face = 0.3; this.y = land_high("isle", this.x, this.z);
    } else {
        this.home_lit = true; this.lit = false;
        this.land_on(1 + random(12));
        this.shut = this.gates_shut();
    }
    this.plan = if home { ["leaf", "vine", "wood"] } else { ["stone", "wood"] };
    this.mode = "stone"; this.slab = []; this.show = (); this.fresh = true;
    this.began = this.time; this.tried = 0; this.tried_at = ""; this.peeked = 0;
}

fn next_press() {
    if this.mode == "stone" {
        if this.show != () { return #{ act: ["spot", "nice"], aim: 1.4, rest: 0.6 }; }
        if this.plan.len() > 0 {
            if this.slab.len() < this.plan.len() { return #{ act: ["spot", "item " + this.plan[this.slab.len()]], aim: 0.5, rest: 0.3 }; }
            this.plan = [];
            return ["spot", "make"];
        }
        if this.slab.len() > 1 { return ["spot", "make"]; }
        return ["spot", "close"];
    }
    switch this.mode {
        "bag" => { return if this.pieces.len() == 0 { ["spot", "close"] } else if this.page != 1 { ["spot", "tab 1"] } else { ["spot", "piece 0"] }; }
        "map" => { return #{ act: ["spot", "close"], aim: 2.0, rest: 0.5 }; }
        "sail" => { return ["spot", "sail " + (if this.isle == 0 { this.best + 1 } else if this.lit { this.isle + 1 } else { 0 })]; }
        "ride" => { return ["spot", "shore " + (if this.next != () && this.next.to != () && this.next.to >= 0 { this.next.to } else { 0 })]; }
        "ending" => { return ["spot", "end stay"]; }
        "ended" => { return ["spot", "on"]; }
        "reply" => { return ["spot", "say 0"]; }
        "walk" | "put" => {}
        _ => { return (); }
    }
    if this.mode == "put" {
        // (It turns about until there's room in front)
        if !this.can_put() { this.face += 0.9; return ["wait", 0.3]; }
        return #{ act: ["spot", "do"], aim: 1.2, rest: 1.0 };
    }
    // What was just made goes down
    if this.pieces.len() > 0 && this.peeked == 0 { this.peeked = 1; return ["spot", "bag"]; }
    if this.peeked == 1 && this.pieces.len() == 0 { this.peeked = 2; return #{ act: ["spot", "map"], aim: 0.8, rest: 0.6 }; }
    if this.time - this.began > 150.0 { return "next"; }
    if this.lead || this.path.len() > 0 || this.asks != () || this.squeeze != () || this.drift != () || this.next == () { return (); }
    // (Giving something to a shy friend: the big button, or else standing still while it comes closer)
    if this.next.job == "still" { let d = this.deed(); return if d != () && d.id == "give" { ["spot", "do"] } else { ["wait", 1.0] }; }
    // (Something that can't be got to, however often it's tried)
    let at = this.next.says + " " + this.x.to_int() + " " + this.z.to_int() + " " + this.shards.len() + " " + this.things.len();
    this.tried = if at == this.tried_at { this.tried + 1 } else { 0 };
    this.tried_at = at;
    if this.tried > 3 { return "next"; }
    #{ act: ["spot", "goal"], aim: 0.7, rest: 0.8 }
}

/* ---- Pressing things ---- */

fn tab_names() { ["Things", "Pieces", "Book", "Letters"] }
fn tabs() { let all = []; for i in 0..4 { all.push(#{ id: "tab " + i, x: 0.04 + i * 0.232, y: 0.13, w: 0.222, h: 0.09, label: tab_names()[i] }); } all }
fn carried() { let all = []; for k in content("shown") { if this.count(k) > 0 { all.push(k); } } all }
fn tile(i, top) { #{ x: 0.045 + (i % 5) * 0.184, y: top + (i / 5) * 0.2, w: 0.174, h: 0.19 } }
fn tool_tile(i) { #{ x: 0.045 + (i % 9) * 0.102, y: 1.175 + (i / 9) * 0.102, w: 0.096, h: 0.096 } }
fn letter_tile(i) { #{ x: 0.05 + (i % 2) * 0.455, y: 0.755 + (i / 2) * 0.098, w: 0.445, h: 0.09 } }
fn recipe_tile(i) { #{ x: 0.045 + (i % 7) * 0.131, y: 0.265 + (i / 7) * 0.13, w: 0.123, h: 0.122 } }
fn closer() { #{ id: "close", x: 0.86, y: 0.025, w: 0.11, h: 0.09, label: "Close" } }
fn book_keys() { content("order") }

fn spots() {
    if this.talking() { return talk_spots(); }
    let all = [];
    switch this.mode {
        "walk" | "put" => {
            let d = this.deed();
            all.push(#{ id: "goal", x: 0.02, y: 0.02, w: 0.7, h: 0.115, label: if this.next == () { "What to do next" } else { this.next.says + ". Go there" } });
            all.push(#{ id: "map", x: 0.87, y: 0.02, w: 0.11, h: 0.11, label: "Map" });
            all.push(#{ id: "left", x: 0.02, y: 0.6, w: 0.09, h: 0.1, label: "Look left" }); all.push(#{ id: "right", x: 0.89, y: 0.6, w: 0.09, h: 0.1, label: "Look right" });
            if this.mode == "walk" { all.push(#{ id: "bag", x: 0.03, y: 1.42, w: 0.15, h: 0.15, label: "Your bag" }); }
            if d != () { all.push(#{ id: "do", x: 0.75, y: 1.34, w: 0.22, h: 0.22, label: d.says }); }
            if this.mode == "put" { all.push(#{ id: "spin", x: 0.55, y: 1.4, w: 0.17, h: 0.16, label: "Turn it" }); all.push(#{ id: "keep", x: 0.03, y: 1.42, w: 0.2, h: 0.13, label: "Not now" }); }
            else if this.camp_near() >= 0 { all.push(#{ id: "up", x: 0.56, y: 1.42, w: 0.17, h: 0.13, label: "Take it up" }); }
        }
        "stone" => {
            all.push(closer());
            if this.show != () { all.push(#{ id: "nice", x: 0.0, y: 0.13, w: 1.0, h: 1.47, label: "Go on" }); return all; }
            for i in 0..this.slab.len() { all.push(#{ id: "slab " + i, x: 0.19 + i * 0.215, y: 0.43, w: 0.19, h: 0.19, label: "Take back " + about(this.slab[i]).name.to_lower() }); }
            if this.slab.len() > 1 { all.push(#{ id: "make", x: 0.2, y: 0.72, w: 0.6, h: 0.13, label: "Make it" }); }
            let have = this.carried(); for i in 0..have.len() { let t = tile(i, 0.94); t.id = "item " + have[i]; t.label = about(have[i]).name + ", " + this.count(have[i]); all.push(t); }
        }
        "bag" => {
            all.push(closer()); all += tabs();
            switch this.page {
                0 => { let have = this.carried(); for i in 0..have.len() { let t = tile(i, 0.27); t.id = "eat " + have[i]; t.label = about(have[i]).name + ", " + this.count(have[i]) + if about(have[i]).food == () { "" } else { ". Eat one" }; all.push(t); } for i in 0..this.tools.len() { let t = tool_tile(i); t.id = "tool " + i; t.label = what_is(this.tools[i]).name; all.push(t); } }
                1 => { for i in 0..min(this.pieces.len(), 12) { let y = 0.27 + (i / 2) * 0.2; let x = 0.045 + (i % 2) * 0.465; all.push(#{ id: "piece " + i, x: x, y: y, w: 0.32, h: 0.185, label: "Place " + name_made(this.pieces[i]) }); all.push(#{ id: "apart " + i, x: x + 0.33, y: y + 0.03, w: 0.11, h: 0.125, label: "Take " + name_made(this.pieces[i]) + " apart" }); } }
                2 => { let keys = book_keys(); for i in 0..keys.len() { let t = recipe_tile(i); t.id = "recipe " + i; t.label = if this.book.contains(keys[i]) { what_is(content("recipes")[keys[i]]).name } else { "Not found yet" }; all.push(t); } }
                _ => {
                    let l = this.stories(); for i in 0..min(l.len(), 4) { all.push(#{ id: "story " + i, x: 0.05, y: 0.265 + i * 0.105, w: 0.9, h: 0.097, label: l[i].says }); }
                    for i in 0..this.pages.len() { let t = letter_tile(i); t.id = "letter " + i; t.label = content("titles")[this.pages[i]]; all.push(t); }
                }
            }
        }
        "map" => { all.push(closer()); }
        "sail" => {
            all.push(closer());
            if this.isle > 0 { all.push(#{ id: "sail 0", x: 0.12, y: 0.62, w: 0.76, h: 0.15, label: "Sail home" }); if this.lit { all.push(#{ id: "sail " + (this.isle + 1), x: 0.12, y: 0.81, w: 0.76, h: 0.15, label: "Sail on to a new island" }); } }
            else { if this.home_lit { all.push(#{ id: "sail " + (this.best + 1), x: 0.12, y: 0.62, w: 0.76, h: 0.15, label: "Sail to a new island" }); if this.best > 0 { all.push(#{ id: "sail " + this.best, x: 0.12, y: 0.81, w: 0.76, h: 0.15, label: "Go back to the last one" }); } } }
        }
        "ride" => { all.push(closer()); let n = 0; for t in this.things { if t.k == "landing" && distance(t.x, t.z, this.x, this.z) > 4.0 { all.push(#{ id: "shore " + n, x: 0.12, y: 0.62 + all.len() * 0.18 - 0.18, w: 0.76, h: 0.15, label: "To " + t.name }); } if t.k == "landing" { n += 1; } } }
        "ending" => { all = [#{ id: "end sail", x: 0.08, y: 1.0, w: 0.4, h: 0.15, label: "Sail home" }, #{ id: "end stay", x: 0.52, y: 1.0, w: 0.4, h: 0.15, label: "Stay here" }]; }
        "reply" => { let q = content("replies")[this.moss - 1]; for i in 0..2 { all.push(#{ id: "say " + i, x: 0.1, y: 0.88 + i * 0.17, w: 0.8, h: 0.145, label: q[i] }); } }
        "ended" => { all = [#{ id: "on", x: 0.14, y: 1.3, w: 0.72, h: 0.13, label: "Go on playing" }]; }
        _ => {}
    }
    all
}
fn camp_near() { if this.place != "isle" { return -1; } let best = -1; let least = 1.7; for i in 0..this.camp.len() { let d = distance(this.camp[i].x, this.camp[i].z, this.x, this.z); if d < least { least = d; best = i; } } best }

fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    let n = 0; let cut = id.index_of(" "); let what = id;
    if cut > 0 { what = id.sub_string(0, cut); n = id.sub_string(cut + 1); if what != "item" && what != "eat" && what != "end" { n = parse_int(n); } }
    switch what {
        "goal" => { sound("tap"); if this.mode == "put" { this.put_down(); } else { this.lead_on(); } }
        "map" => { this.mode = "map"; this.stop_here(); sound("tap"); }
        "left" => { this.yaw_to += 0.7854; sound("tap"); } "right" => { this.yaw_to -= 0.7854; sound("tap"); }
        "bag" => { this.mode = "bag"; this.stop_here(); sound("tap"); }
        "do" => { return if this.act() { "keep" } else { false }; }
        "spin" => { this.spin += 15.0; sound("tap"); }
        "keep" => { this.pieces.insert(0, this.hold); this.hold = (); this.mode = "walk"; this.fresh = true; sound("tap"); }
        "up" => { let i = this.camp_near(); if i >= 0 { this.take_up(i); } }
        "close" => { this.mode = "walk"; this.show = (); this.slab = []; this.fresh = true; sound("tap"); }
        "nice" => { if this.tick < 0.5 { return false; } let m = this.show; this.show = (); if this.pieces.len() > 0 && m.from != () && this.camp.len() == 0 { this.mode = "walk"; } this.fresh = true; sound("tap"); }
        "slab" => { this.slab.remove(n); sound("unpick"); }
        "item" => { let used = 0; for s in this.slab { if s == n { used += 1; } } if this.slab.len() < 3 && used < this.count(n) { this.slab.push(n); sound("pick"); } else { sound("no"); return false; } }
        "make" => { this.craft(); }
        "tab" => { this.page = n; sound("tap"); }
        "eat" => { if about(n).food == () { sound("no"); this.say_so(about(n).says); } else { this.eat(n); } }
        "piece" => { this.hold = this.pieces[n]; this.pieces.remove(n); this.spin = 0.0; this.mode = "put"; this.fresh = true; sound("tap"); }
        "apart" => { this.take_apart(n); }
        "recipe" => { sound("tap"); let key = book_keys()[n]; if this.book.contains(key) { this.show = #{ id: content("recipes")[key], key: key }; this.say_so(what_is(this.show.id).says); } else { let part = key.split("+"); this.say_so("Something with " + about(part[n % part.len()]).a); } }
        "letter" => { this.tell_again("page" + this.pages[n]); }
        "story" => { let l = this.stories(); if n >= l.len() { return false; } let id = l[n].id; this.side = if this.side == id { "" } else { id }; this.fresh = true; sound(if this.side == "" { "unpick" } else { "pick" }); }
        "tool" => { let id = this.tools[n]; if what_is(id).wear != () { this.hat = if this.hat == id { "" } else { id }; sound("pick"); } else { sound("tap"); } this.say_so(what_is(id).says); }
        "say" => { this.answers.push(n); this.mode = "walk"; this.fresh = true; sound("splash"); this.say_so("Back in the bottle, and off it floats"); }
        "sail" => { sound("sail"); this.mode = "walk"; this.fade = 1.0; this.best = max(this.best, if n > this.best + 1 { this.best } else { this.best }); this.land_on(n); this.shut = this.gates_shut(); if n > 0 { this.tell("isle"); } }
        "shore" => { let k = 0; for t in this.things { if t.k == "landing" { if k == n { this.x = t.x; this.z = t.z; this.y = land_high("isle", t.x, t.z); this.dry = [t.x, t.z]; } k += 1; } } this.mode = "walk"; this.fade = 1.0; this.close = []; this.near = -1; this.fresh = true; sound("splash"); }
        "end" => { this.ended = n; this.mode = "ended"; this.tick = 0.0; sound("win"); this.tell_again(if n == "sail" { "sail" } else { "stay" }); }
        "on" => { this.mode = "walk"; this.fresh = true; sound("tap"); }
        _ => { return false; }
    }
    "keep"
}
fn stop_here() { this.path = []; this.lead = false; this.stick_up(); this.down = (); }

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.mode == "walk" || this.mode == "put" {
        if is_steering(key) { return true; }
        switch key {
            "e" | " " | "Enter" => { return if this.act() { "keep" } else { true }; }
            "g" => { return this.on_spot("goal"); } "b" => { return if this.mode == "walk" { this.on_spot("bag") } else { this.on_spot("keep") }; } "m" => { return this.on_spot("map"); }
            "q" => { return this.on_spot("left"); } "c" => { return this.on_spot("right"); }
            "t" => { return this.on_spot(if this.mode == "put" { "spin" } else { "up" }); }
            "Backspace" => { if this.mode == "put" { return this.on_spot("keep"); } return false; }
            _ => { return false; }
        }
    }
    if key == "Backspace" || key == "Escape" { if this.mode != "ending" && this.mode != "reply" && this.mode != "ended" && this.mode != "sleep" { return this.on_spot("close"); } }
    if key == "b" && this.mode == "bag" { return this.on_spot("close"); }
    if key == "m" && this.mode == "map" { return this.on_spot("close"); }
    if key == "t" && this.mode == "bag" { this.page = (this.page + 1) % 4; sound("tap"); return "keep"; }
    false
}
fn on_press(x, y) { if this.talking() || (this.mode != "walk" && this.mode != "put") { return false; } this.stick_down(x, y); this.down = [x, y, this.time]; true }
fn on_move(x, y) { if this.stick == () { return false; } this.stick_move(x, y); if this.down != () && distance(x, y, this.down[0], this.down[1]) > 0.03 { this.down = (); } true }
// A short tap walks there, and uses what's there
fn on_release(x, y) {
    let tap = this.down; this.down = (); this.stick_up();
    if tap == () || this.mode != "walk" || this.time - tap[2] > 0.35 { return true; }
    this.set_camera();
    let p = land_seen(this.on_place(), x, y);
    if p == () { return true; }
    for i in this.close { let t = this.things[i]; if (t.open ?? false) || t.after != () { continue; } if distance(t.x, t.z, p.x, p.z) < 1.1 { this.walk_to(t.x, t.z, if about(t.k) == () { (t.r ?? 0.0) + 1.0 } else { 0.4 }); return true; } }
    if !this.walk_to(p.x, p.z, 0.5) { this.say_so("Can't get there from here"); }
    true
}

/* ---- The sky ---- */

fn hour() {
    let keys = [[0.0, "dawn1", "dawn2", "sea2", 0.5], [0.09, "day1", "day2", "sea1", 1.0], [0.56, "day1", "day2", "sea1", 1.0], [0.66, "dusk1", "dusk2", "sea2", 0.7], [0.72, "dusk1", "dusk2", "sea3", 0.5], [0.8, "night1", "night2", "sea4", 0.45], [0.93, "night1", "night2", "sea4", 0.45], [1.0, "dawn1", "dawn2", "sea2", 0.5]];
    let k = 0; while k < 6 && this.day > keys[k + 1][0] { k += 1; }
    let a = keys[k]; let b = keys[k + 1]; let part = (limit((this.day - a[0]) / (b[0] - a[0]), 0.0, 1.0) * 24.0).round() / 24.0;
    let all = []; for i in 1..4 { all.push(mix(a[i], b[i], part)); }
    all.push(a[4] + (b[4] - a[4]) * part);
    if this.raining() { all[0] = mix(all[0], "#76849e", 0.6); all[1] = mix(all[1], "#a9b6c6", 0.6); all[2] = mix(all[2], "#4c7488", 0.4); all[3] = all[3] * 0.55; }
    all
}
// How much of the night's dark there is
fn night() { limit(min((this.day - 0.7) / 0.08, (0.985 - this.day) / 0.05), 0.0, 1.0) }

/* ---- Small helpers for solid things ---- */

fn bl(x, y, z, w, h, d, c) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.04, color: c }); }
fn wd(x, y, z, w, h, d, c, turn) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.03, color: c, look: "wood", turn: turn }); }
fn log(x, y, z, w, long, c, turn, roll) { solid_can(#{ x: x, y: y, z: z, w: w, h: long, round: 0.04, color: c, look: "wood", turn: turn, roll: roll }); }
fn cn(x, y, z, w, h, c) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, round: 0.02, color: c }); }
fn cn(x, y, z, w, h, c, top) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, top: top, round: 0.02, color: c }); }
fn ba(x, y, z, w, h, c) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w, color: c }); }
fn lit3(x, y, z, w, h, c) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w, color: c, look: "glow" }); }
fn stone3(x, y, z, w, h, c, n) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w * 0.86, color: c, look: "rock", turn: n * 47 }); }
// A leaf that hangs over from a place
fn frond(x, y, z, long, wide, a, drop, c) { for k in 0..3 { let far = long * (0.18 + k * 0.29); let low = drop * (k * k * 0.16 + k * 0.05); solid_ball(#{ x: x + sin(a) * far, y: y + 0.08 * long - low, z: z + cos(a) * far, w: wide * [0.8, 1.0, 0.62][k], h: 0.09, d: long * 0.44, turn: a * deg(), tilt: 6 + (k + drop) * 17, color: if k == 1 { c } else { mix(c, "#103818", 0.1 + k * 0.03) } }); } }
fn flower3(x, y, z, c) { cn(x, y + 0.14, z, 0.045, 0.28, "stem"); for k in 0..4 { ba(x + sin(k * 1.571) * 0.09, y + 0.3, z + cos(k * 1.571) * 0.09, 0.15, 0.08, c); } ba(x, y + 0.33, z, 0.1, 0.08, "gold"); }

/* ---- What grows by itself. Each is made around where it stands ---- */

fn grown(what, n) {
    let name = what + " " + n;
    if !model(name) { return name; }
    switch what {
        "palm" => {
            let lean = 0.25 + n * 0.14; let a = n * 1.9; let h = 2.5 + (n % 3) * 0.35;
            for k in 0..4 { let p = (k + 0.5) / 4.0; solid_can(#{ x: sin(a) * lean * p * p * 1.5, y: h * p, z: cos(a) * lean * p * p * 1.5, w: 0.36 - p * 0.13, h: h / 4.0 + 0.08, top: 0.86, round: 0.03, turn: a * deg(), tilt: lean * p * 34, color: if k % 2 == 0 { "palmtrunk" } else { "palmtrunk2" } }); }
            let tx = sin(a) * lean * 1.5; let tz = cos(a) * lean * 1.5;
            for k in 0..7 { frond(tx, h, tz, 1.55 + (k % 2) * 0.2, 0.42, k * 0.898 + n, 0.85 + (k % 3) * 0.2, if k % 2 == 0 { "palmleaf" } else { "palmleaf2" }); }
            for k in 0..3 { ba(tx + sin(k * 2.1) * 0.17, h - 0.14, tz + cos(k * 2.1) * 0.17, 0.23, 0.25, "coconut"); }
        }
        "tree" => { solid_tree(#{ w: 1.9, h: 2.7 + n * 0.12, color: if n % 2 == 0 { "leaves" } else { "leaves2" }, trunk: "trunk", seed: n + 1 }); }
        "pine" => { solid_tree(#{ w: 1.5, h: 2.7 + n * 0.12, color: if n % 2 == 0 { "pines" } else { "pines2" }, trunk: "trunk", seed: n + 11, kind: "pine" }); ba(0.0, 2.45 + n * 0.12, 0.0, 0.42, 0.3, "snow"); }
        "gloomtree" => { solid_tree(#{ w: 2.0, h: 2.4, color: if n % 2 == 0 { "gloomleaf" } else { "gloomleaf2" }, trunk: "gloomtrunk", seed: n + 21 }); for k in 0..4 { solid_stalk(#{ x: sin(k * 1.6 + n) * 0.7, y: 0.8, z: cos(k * 1.6 + n) * 0.7, w: 0.06, h: 0.8, color: "vine", flow: 1.0 }); } }
        "dead" => { for k in 0..3 { solid_stalk(#{ x: 0, y: k * 0.55, z: 0, w: 0.24 - k * 0.05, h: 1.4 - k * 0.2, top: 0.2, lean_x: sin(k * 2.2 + n) * 0.7, lean_z: cos(k * 2.2 + n) * 0.7, color: "char" }); } solid_stalk(#{ w: 0.32, h: 1.7, top: 0.3, color: "char" }); }
        "fern" => { for k in 0..5 { frond(0, 0.12, 0, 0.75 + (k % 3) * 0.12, 0.28, k * 1.257 + n, 0.4, if k % 2 == 0 { "fern" } else { "leaves2" }); } }
        "tuft" => { for k in 0..5 { solid_stalk(#{ x: sin(k * 1.3) * 0.1, z: cos(k * 1.3) * 0.1, w: 0.09, d: 0.03, h: 0.42 + (k % 2) * 0.16, top: 0.1, lean_x: sin(k * 1.3 + n) * 0.6, lean_z: cos(k * 1.3 + n) * 0.6, color: "tuft" }); } }
        "flowers" => { for k in 0..3 { flower3(sin(k * 2.1 + n) * 0.42, 0.0, cos(k * 2.1 + n) * 0.38, ["rose", "gold", "light", "violet", "sky"][(k + n) % 5]); } }
        "reeds" => { for k in 0..7 { let x = sin(k * 2.4 + n) * 0.32; let z = cos(k * 2.4 + n) * 0.32; solid_stalk(#{ x: x, z: z, w: 0.07, h: 1.1 + (k % 3) * 0.25, top: 0.5, lean_x: x * 0.4, lean_z: z * 0.4, color: "reed" }); if k % 2 == 0 { solid_can(#{ x: x * 1.45, y: 1.12 + (k % 3) * 0.25, z: z * 1.45, w: 0.14, h: 0.34, round: 0.06, color: "brown" }); } } }
        "caps" => { for k in 0..3 { let s = [0.9, 0.55, 0.42][k]; let x = [0.0, 0.5, -0.4][k]; let z = [0.0, 0.25, 0.35][k]; cn(x, 0.3 * s, z, 0.24 * s, 0.6 * s, "cream", 0.8); solid_ball(#{ x: x, y: 0.66 * s, z: z, w: 0.95 * s, h: 0.55 * s, d: 0.95 * s, color: ["violet", "capblue"][n % 2] }); for m in 0..4 { ba(x + sin(m * 1.6) * 0.28 * s, 0.84 * s, z + cos(m * 1.6) * 0.28 * s, 0.13 * s, 0.1 * s, "light"); } } }
        "coral" => { for k in 0..6 { solid_stalk(#{ x: sin(k * 1.05) * 0.2, z: cos(k * 1.05) * 0.2, w: 0.26, h: 0.9 + (k % 3) * 0.3, top: 0.7, lean_x: sin(k * 1.05) * 0.6, lean_z: cos(k * 1.05) * 0.6, color: ["rose", "orange", "violet"][n % 3] }); } }
        _ => { let c = switch what { "snowstone" => "icerock", "blackstone" => "darkrock", _ => "rock" }; stone3(0, 0.22, 0, 1.05, 0.95, c, n); stone3(0.42, 0.1, 0.28, 0.55, 0.5, c, n + 3); if what == "snowstone" { ba(0, 0.6, 0, 0.7, 0.24, "snow"); } }
    }
    end_model(); name
}

// The trees and stones in one square of an island. (What it's made of has to be there before it)
fn wood_of(cx, cz) {
    let name = "wood " + cx + " " + cz; let v = this.isle + 1;
    if model("known " + name, v) {
        end_model();
        let bits = scatter_at(this.info, cx, cz); let names = [];
        for s in bits { names.push(s[0] + " " + ((s[1] * 7.0 + s[2] * 3.0).to_int() % 3)); }
        for again in 0..2 { for s in bits { grown(s[0], (s[1] * 7.0 + s[2] * 3.0).to_int() % 3); } }
        if model(name, v) { for i in 0..bits.len() { let s = bits[i]; solid_model(names[i], #{ x: s[1], y: s[3] - 0.04, z: s[2], turn: (s[1] * 53.0) % 360.0, size: s[4] }); } end_model(); }
    }
    solid_model(name, #{ sway: 0.012 });
}
// The same from far above, for the map: one plain tree for each
fn wood_far(cx, cz) {
    let name = "far " + cx + " " + cz;
    if model(name, this.isle + 1) {
        for s in scatter_at(this.info, cx, cz) {
            let c = switch s[0] { "palm" => "palmleaf", "tree" => "leaves", "pine" => "pines", "gloomtree" => "gloomleaf", "dead" => "char", "coral" => "rose", _ => "" };
            if c != "" { solid_tree(#{ x: s[1], y: s[3], z: s[2], w: 2.6, h: 2.9, color: c, trunk: "trunk", seed: 3, kind: if s[0] == "pine" { "pine" } else { "leafy" } }); }
        }
        end_model();
    }
    solid_model(name, #{});
}

/* ---- What you can pick up, and what you make ---- */

fn item3(k, x, y, z, s) {
    let name = "item " + k;
    if model(name) {
        switch k {
            "wood" => { log(0, 0.13, 0, 0.24, 1.0, "driftwood", 20, 90); log(0.05, 0.3, 0.08, 0.2, 0.85, "driftwood2", -35, 90); log(-0.2, 0.2, 0.26, 0.11, 0.6, "driftwood", 60, 80); }
            "stone" => { stone3(0, 0.16, 0, 0.55, 0.42, "pebble", 1); stone3(0.27, 0.1, 0.2, 0.34, 0.28, "pebble2", 2); }
            "shell" => { for i in 0..5 { solid_ball(#{ x: (i - 2) * 0.1, y: 0.2, z: 0, w: 0.13, h: 0.42 - abs(i - 2) * 0.05, d: 0.16, roll: (i - 2) * 17, tilt: -20, color: if i % 2 == 0 { "shellc" } else { "light" } }); } ba(0, 0.05, 0.03, 0.22, 0.14, "shellc"); }
            "vine" => { for i in 0..10 { let q = i * 0.63; solid_ball(#{ x: sin(q) * 0.24, y: 0.12 + (i % 2) * 0.05, z: cos(q) * 0.24, w: 0.2, h: 0.13, d: 0.13, turn: q * deg(), color: if i % 3 == 0 { "vine2" } else { "vine" } }); } frond(0.2, 0.15, 0.1, 0.4, 0.18, 1.0, 0.2, "leaves2"); frond(-0.2, 0.15, 0.1, 0.4, 0.18, -1.2, 0.2, "leaves2"); }
            "leaf" => { frond(-0.25, 0.12, -0.2, 0.85, 0.36, 0.5, 0.12, "palmleaf"); frond(0.25, 0.18, -0.2, 0.85, 0.36, -0.5, 0.12, "palmleaf2"); }
            "clay" => { ba(0, 0.13, 0, 0.55, 0.36, "clayc"); ba(0.2, 0.1, 0.16, 0.34, 0.26, "clayc2"); ba(-0.17, 0.26, 0.05, 0.26, 0.22, "clayc2"); }
            "crystal" => { for i in 0..4 { solid_can(#{ x: (i - 1.5) * 0.15, y: 0.26 + (i % 2) * 0.09, z: (i % 2) * 0.1, w: 0.17, h: 0.6 + (i % 2) * 0.22, top: 0.2, sides: 6, roll: (i - 1.5) * 16, color: ["gem", "gem2"][i % 2], look: "glow" }); } }
            "feather" => { solid_ball(#{ x: 0, y: 0.32, z: 0, w: 0.22, h: 0.8, d: 0.05, roll: 24, color: "sky" }); solid_ball(#{ x: 0.1, y: 0.46, z: 0.02, w: 0.13, h: 0.42, d: 0.06, roll: 24, color: "light" }); cn(-0.17, 0.05, 0, 0.035, 0.3, "light"); }
            "cloth" => { solid_block(#{ x: 0, y: 0.1, z: 0, w: 0.75, h: 0.14, d: 0.55, round: 0.06, turn: 14, color: "cream" }); solid_block(#{ x: 0.04, y: 0.2, z: 0.02, w: 0.62, h: 0.12, d: 0.45, round: 0.05, turn: 6, color: "sail" }); solid_block(#{ x: 0.04, y: 0.265, z: 0.02, w: 0.12, h: 0.02, d: 0.45, turn: 6, color: "red" }); }
            "fruit" => { ba(0, 0.22, 0, 0.44, 0.42, "sunfruit"); ba(0.26, 0.16, 0.16, 0.33, 0.31, "sunfruit2"); frond(0, 0.42, 0, 0.32, 0.15, 0.8, 0.1, "leaves"); cn(0, 0.45, 0, 0.05, 0.12, "stem"); }
            "coco" => { ba(0, 0.23, 0, 0.48, 0.46, "coconut"); ba(0.33, 0.17, 0.12, 0.38, 0.34, "coconut2"); solid_ball(#{ x: 0.33, y: 0.24, z: 0.13, w: 0.28, h: 0.2, d: 0.28, color: "light" }); }
            "pepper" => { for i in 0..3 { solid_can(#{ x: (i - 1) * 0.2, y: 0.24 + (i % 2) * 0.05, z: (i % 2) * 0.12, w: 0.19, h: 0.46, top: 2.0, round: 0.08, roll: 180 + (i - 1) * 18, color: "pepperc", look: "jelly" }); cn((i - 1) * 0.24, 0.5 + (i % 2) * 0.05, (i % 2) * 0.12, 0.05, 0.12, "stem"); } }
            "glowcap" => { for i in 0..3 { let q = [1.0, 0.7, 0.55][i]; let gx = [0.0, 0.3, -0.25][i]; let gz = [0.0, 0.12, 0.16][i]; cn(gx, 0.17 * q, gz, 0.12 * q, 0.34 * q, "cream"); lit3(gx, 0.38 * q, gz, 0.46 * q, 0.3 * q, "glowcap"); } }
            "mint" => { for i in 0..6 { solid_ball(#{ x: sin(i * 1.05) * 0.17, y: 0.2 + (i % 2) * 0.12, z: cos(i * 1.05) * 0.17, w: 0.26, h: 0.12, d: 0.34, turn: i * 60, tilt: 24, color: if i % 2 == 0 { "mintc" } else { "mintc2" } }); } ba(0, 0.36, 0, 0.13, 0.16, "light"); }
            "plum" => { for i in 0..3 { ba([0.0, 0.25, -0.2][i], [0.35, 0.2, 0.17][i], [0.0, 0.1, 0.12][i], 0.32, 0.32, "plumc"); } solid_stalk(#{ x: 0, y: 0.45, z: 0, w: 0.04, h: 0.3, lean_x: 0.4, color: "stem" }); }
            _ => { cn(0, 0.15, 0, 0.6, 0.28, "bowl", 1.3); ba(0, 0.3, 0, 0.6, 0.18, switch k { "stew" => "pepperc", "glowsoup" => "glowcap", "mintroll" => "mintc", "fluff" => "plumc", _ => "sunfruit" }); for i in 0..3 { ba(sin(i * 2.1) * 0.14, 0.38, cos(i * 2.1) * 0.14, 0.15, 0.1, "light"); } }
        }
        end_model();
    }
    solid_model(name, #{ x: x, y: y, z: z, size: s });
}

fn piece3(m) {
    let id = m.id;
    if id == "curio" {
        // An odd little thing, out of whatever it's made of
        let name = "curio " + m.key;
        if model(name) { cn(0, 0.06, 0, 0.8, 0.12, "pebble2", 0.9); end_model(); }
        return name;
    }
    let name = "piece " + id + (m.grows ?? "");
    if !model(name) { return name; }
    switch id {
        "campfire" => { for i in 0..8 { stone3(sin(i * 0.785) * 0.52, 0.1, cos(i * 0.785) * 0.52, 0.3, 0.26, if i % 2 == 0 { "pebble" } else { "pebble2" }, i); } for i in 0..3 { log(0, 0.2, 0, 0.14, 0.85, "driftwood", i * 60, 74); } }
        "bell" => { for side in [-1, 1] { log(side * 0.62, 0.85, 0, 0.13, 1.7, "driftwood", 0, 0); } log(0, 1.68, 0, 0.12, 1.5, "driftwood2", 0, 90); solid_can(#{ y: 1.12, w: 0.72, h: 0.72, top: 0.45, round: 0.08, color: "gem2", look: "jelly" }); solid_can(#{ y: 0.76, w: 0.82, h: 0.1, round: 0.04, color: "gem" }); ba(0, 0.66, 0, 0.2, 0.2, "gold"); }
        "sundial" => { solid_can(#{ y: 0.35, w: 0.5, h: 0.7, top: 0.8, round: 0.05, color: "pebble2", look: "rock" }); solid_can(#{ y: 0.76, w: 1.15, h: 0.16, round: 0.06, color: "slabtop" }); for i in 0..12 { let q = i * 0.5236; ba(sin(q) * 0.46, 0.85, cos(q) * 0.46, if i % 3 == 0 { 0.11 } else { 0.06 }, 0.05, "gold"); } solid_can(#{ y: 1.05, z: -0.05, w: 0.16, h: 0.6, top: 0.1, tilt: 24, sides: 6, color: "gem" }); }
        "bed" => { wd(0, 0.12, 0, 1.15, 0.2, 1.8, "driftwood2", 0); for i in 0..6 { solid_ball(#{ x: 0, y: 0.27, z: -0.7 + i * 0.28, w: 1.2, h: 0.16, d: 0.4, color: if i % 2 == 0 { "palmleaf" } else { "palmleaf2" } }); } solid_ball(#{ x: 0, y: 0.38, z: -0.66, w: 0.8, h: 0.24, d: 0.36, color: "cream" }); }
        "hut" => { for k in 0..4 { log([-0.95, 0.95, -0.95, 0.95][k], 0.75, [-0.8, -0.8, 0.8, 0.8][k], 0.16, 1.5, "driftwood", 0, 0); } wd(0, 0.6, -0.85, 1.9, 1.1, 0.1, "driftwood2", 0); wd(-0.95, 0.5, 0, 0.1, 0.9, 1.6, "driftwood", 0); wd(0.95, 0.5, 0, 0.1, 0.9, 1.6, "driftwood", 0); for r in 0..3 { for k in 0..6 { frond((k - 2.5) * 0.42, 1.95 - r * 0.2, (r - 1) * 0.1, 1.3, 0.5, if k % 2 == 0 { 0.15 } else { 2.99 }, 0.55 + r * 0.15, if (k + r) % 2 == 0 { "palmleaf" } else { "thatch" }); } } }
        "tent" => { for side in [-1, 1] { solid_block(#{ x: side * 0.52, y: 0.62, z: 0, w: 0.07, h: 1.6, d: 1.8, roll: side * -40, round: 0.02, color: if side < 0 { "sail" } else { "cream" } }); solid_block(#{ x: side * 0.56, y: 0.62, z: 0.5, w: 0.07, h: 1.6, d: 0.2, roll: side * -40, color: "red" }); } log(0, 1.22, 0, 0.1, 2.1, "driftwood", 90, 90); }
        "lantern" => { log(0, 0.55, 0, 0.12, 1.1, "driftwood", 0, 0); log(0.18, 1.05, 0, 0.08, 0.45, "driftwood", 0, 90); solid_ball(#{ x: 0.36, y: 0.8, z: 0, w: 0.3, h: 0.36, d: 0.3, color: "glowcap", look: "glow" }); cn(0.36, 1.0, 0, 0.26, 0.08, "shellc"); }
        "torchpost" => { log(0, 0.7, 0, 0.13, 1.4, "driftwood", 0, 0); solid_can(#{ x: 0, y: 1.55, z: 0, w: 0.34, h: 0.55, top: 0.2, sides: 6, color: "gem", look: "glow" }); }
        "table" => { cn(0, 0.52, 0, 1.2, 0.12, "driftwood"); solid_can(#{ x: 0, y: 0.52, z: 0, w: 1.2, h: 0.13, round: 0.03, color: "driftwood2", look: "wood" }); log(0, 0.25, 0, 0.36, 0.5, "driftwood", 0, 0); }
        "stool" => { stone3(0, 0.2, 0, 0.55, 0.42, "pebble", 3); solid_ball(#{ x: 0, y: 0.42, z: 0, w: 0.62, h: 0.18, d: 0.62, color: "palmleaf" }); }
        "fence" => { for k in 0..5 { log((k - 2) * 0.32, 0.4 + (k % 2) * 0.04, 0, 0.17, 0.85, if k % 2 == 0 { "driftwood" } else { "driftwood2" }, 0, 0); } log(0, 0.5, 0.1, 0.09, 1.6, "driftwood2", 0, 90); }
        "path" => { for k in 0..4 { solid_can(#{ x: [-0.3, 0.32, -0.25, 0.3][k], y: 0.03, z: [-0.32, -0.24, 0.3, 0.36][k], w: 0.52, h: 0.1, round: 0.04, color: if k % 2 == 0 { "pebble" } else { "pebble2" }, look: "rock" }); } }
        "hammock" => { for side in [-1, 1] { log(side * 1.15, 0.7, 0, 0.16, 1.45, "driftwood", 0, side * 8); } for k in 0..7 { let p = (k - 3) / 3.0; solid_block(#{ x: p * 0.95, y: 0.52 + p * p * 0.5, z: 0, w: 0.36, h: 0.06, d: 0.75, roll: 0.0 - p * 42, round: 0.02, color: if k % 2 == 0 { "sail" } else { "sky" } }); } }
        "flag" => { log(0, 1.0, 0, 0.1, 2.0, "driftwood", 0, 0); solid_block(#{ x: 0.42, y: 1.62, z: 0, w: 0.75, h: 0.5, d: 0.04, round: 0.02, color: "hero" }); solid_star(#{ x: 0.42, y: 1.62, z: 0.04, size: 0.3, d: 0.05, color: "light" }); }
        "wall" => { solid_block(#{ x: 0, y: 0.45, z: 0, w: 1.6, h: 0.9, d: 0.36, round: 0.05, color: "pebble", look: "stone" }); solid_block(#{ x: 0, y: 0.92, z: 0, w: 1.7, h: 0.12, d: 0.44, round: 0.04, color: "clayc" }); }
        "pot" => { cn(0, 0.28, 0, 0.62, 0.54, "clayc", 1.35); cn(0, 0.54, 0, 0.72, 0.08, "clayc2"); ba(0, 0.72, 0, 0.8, 0.5, "leaves"); ba(0.2, 0.9, 0.1, 0.5, 0.4, "leaves2"); }
        "vase" => { ba(0, 0.28, 0, 0.5, 0.52, "clayc"); cn(0, 0.58, 0, 0.2, 0.2, "clayc", 1.4); for k in 0..3 { frond(0, 0.6, 0, 0.45, 0.2, k * 2.1, 0.0, "leaves2"); } flower3(0, 0.55, 0, "rose"); }
        "bench" => { wd(0, 0.42, 0, 1.6, 0.12, 0.5, "driftwood", 0); for k in [-0.55, 0.55] { solid_block(#{ x: k, y: 0.18, z: 0, w: 0.26, h: 0.38, d: 0.44, round: 0.05, color: "clayc" }); } }
        "chime" => { for k in [-0.5, 0.5] { log(k, 0.8, 0, 0.1, 1.6, "driftwood", 0, 0); } log(0, 1.55, 0, 0.09, 1.3, "driftwood2", 0, 90); for k in 0..4 { let x = -0.36 + k * 0.24; cn(x, 1.25 - (k % 2) * 0.1, 0, 0.025, 0.5, "vine"); solid_ball(#{ x: x, y: 0.98 - (k % 2) * 0.12, z: 0, w: 0.2, h: 0.22, d: 0.09, color: if k % 2 == 0 { "shellc" } else { "light" } }); } }
        "windmill" => { log(0, 0.9, 0, 0.15, 1.8, "driftwood", 0, 0); for k in 0..4 { solid_ball(#{ x: sin(k * 1.571 + 0.4) * 0.45, y: 1.75 + cos(k * 1.571 + 0.4) * 0.45, z: 0.15, w: 0.24, h: 0.85, d: 0.06, roll: k * 90 + 23, color: if k % 2 == 0 { "palmleaf" } else { "palmleaf2" } }); } ba(0, 1.75, 0.2, 0.2, 0.2, "gold"); }
        "rug" => { for k in 0..7 { solid_block(#{ x: (k - 3) * 0.24, y: 0.03, z: 0, w: 0.25, h: 0.05, d: 1.3, round: 0.02, color: ["palmleaf", "vine2", "thatch"][k % 3] }); } }
        "arch" => { for side in [-1, 1] { for k in 0..3 { stone3(side * 0.75, 0.25 + k * 0.42, 0, 0.55, 0.52, if k % 2 == 0 { "pebble" } else { "pebble2" }, k + side); } } for k in 0..3 { stone3((k - 1) * 0.48, 1.62 + if k == 1 { 0.12 } else { 0.0 }, 0, 0.6, 0.46, "pebble", k + 5); } for k in 0..4 { frond((k - 1.5) * 0.36, 1.85, 0.12, 0.42, 0.2, k * 0.6 - 0.9, 0.9, "vine2"); } }
        "well" => { for k in 0..9 { stone3(sin(k * 0.7) * 0.55, 0.22, cos(k * 0.7) * 0.55, 0.42, 0.5, if k % 2 == 0 { "pebble" } else { "pebble2" }, k); } cn(0, 0.3, 0, 0.95, 0.1, "sea1"); for k in [-0.55, 0.55] { log(k, 0.9, 0, 0.1, 1.3, "driftwood", 0, 0); } solid_can(#{ x: 0, y: 1.65, z: 0, w: 1.7, h: 0.6, top: 0.05, sides: 6, color: "clayc" }); }
        "stonegoo" => { solid_ball(#{ x: 0, y: 0.42, z: 0, w: 0.95, h: 1.0, d: 0.9, color: "pebble", look: "rock" }); cn(0, 0.08, 0, 1.15, 0.2, "pebble2", 0.85); for k in [-0.17, 0.17] { ba(k, 0.6, 0.38, 0.2, 0.24, "light"); ba(k, 0.6, 0.47, 0.1, 0.13, "dark"); } solid_ball(#{ x: 0, y: 0.4, z: 0.43, w: 0.24, h: 0.08, d: 0.08, color: "dark" }); }
        "vane" => { log(0, 0.8, 0, 0.09, 1.6, "driftwood", 0, 0); solid_ball(#{ x: 0, y: 1.6, z: 0, w: 1.0, h: 0.3, d: 0.05, color: "sky" }); solid_ball(#{ x: 0.42, y: 1.62, z: 0, w: 0.3, h: 0.44, d: 0.06, color: "light" }); }
        "swing" => { for side in [-1, 1] { log(side * 0.8, 0.95, 0, 0.13, 2.0, "driftwood", 0, side * 7); cn(side * 0.32, 1.15, 0, 0.05, 1.4, "vine"); } log(0, 1.88, 0, 0.13, 1.7, "driftwood2", 0, 90); wd(0, 0.45, 0, 0.8, 0.1, 0.4, "driftwood", 0); }
        "drum" => { cn(0, 0.32, 0, 0.75, 0.6, "clayc", 1.15); solid_can(#{ x: 0, y: 0.64, z: 0, w: 0.88, h: 0.08, round: 0.03, color: "sail" }); for k in 0..6 { cn(sin(k * 1.05) * 0.4, 0.36, cos(k * 1.05) * 0.4, 0.05, 0.5, "red"); } }
        "basket" => { cn(0, 0.22, 0, 0.7, 0.42, "vine2", 1.3); for k in 0..3 { solid_can(#{ x: 0, y: 0.1 + k * 0.14, z: 0, w: 0.76 + k * 0.08, h: 0.06, round: 0.02, color: "thatch" }); } ba(-0.12, 0.44, 0, 0.32, 0.3, "sunfruit"); ba(0.16, 0.44, 0.08, 0.3, 0.28, "coconut"); }
        "kite" => { log(0, 0.6, 0, 0.08, 1.2, "driftwood", 0, 0); solid_block(#{ x: 0.1, y: 1.7, z: 0, w: 0.75, h: 0.75, d: 0.04, roll: 45, round: 0.02, color: "rose" }); solid_block(#{ x: 0.1, y: 1.7, z: 0.03, w: 0.36, h: 0.36, d: 0.04, roll: 45, color: "gold" }); for k in 0..3 { ba(0.05 - k * 0.12, 1.05 - k * 0.16, 0, 0.13, 0.1, "sky"); } }
        "castle" => { solid_can(#{ y: 0.18, w: 1.3, h: 0.36, top: 0.9, round: 0.04, color: "sandrock", look: "sand" }); for k in 0..4 { let x = [-0.4, 0.4, -0.4, 0.4][k]; let z = [-0.35, -0.35, 0.35, 0.35][k]; cn(x, 0.5, z, 0.36, 0.5, "castle"); cn(x, 0.85, z, 0.42, 0.26, "shellc", 0.05); } cn(0, 0.62, 0, 0.5, 0.8, "castle"); cn(0, 1.15, 0, 0.6, 0.36, "rose", 0.05); }
        _ => { cn(0, 0.2, 0, 0.6, 0.4, "pebble"); }
    }
    end_model(); name
}
fn draw_piece(m, x, y, z, turn, ripe) {
    solid_model(piece3(m), #{ x: x, y: y, z: z, turn: turn });
    if m.id == "curio" { let up = 0.1; for i in 0..m.parts.len() { item3(m.parts[i], x, y + up, z, 0.95 - i * 0.14); up += 0.4; } }
    if m.id == "campfire" { fire3(x, y + 0.15, z, 1.0); }
    if m.id == "pot" && ripe { item3(m.grows, x, y + 0.85, z + 0.08, 0.75); }
}
fn fire3(x, y, z, s) { draw_flames(x, y, z, 0.78 * s); }

/* ---- What stands on the island ---- */

fn stand3(k, t) {
    let name = "stand " + k + if k == "tower" && t.big ?? false { " big" } else { "" };
    if !model(name) { return name; }
    switch k {
        "flat" => { solid_can(#{ y: 0.3, w: 1.75, h: 0.6, top: 1.12, round: 0.12, color: "slab", look: "rock" }); solid_can(#{ y: 0.62, w: 1.8, h: 0.1, round: 0.05, color: "slabtop" }); for i in 0..3 { let q = i * 2.09 + 0.5; solid_can(#{ x: sin(q) * 0.45, y: 0.68, z: cos(q) * 0.42, w: 0.44, h: 0.03, color: "slab" }); } for i in 0..5 { flower3(sin(i * 1.3 + 2.0) * 1.12, -0.05, cos(i * 1.3 + 2.0) * 1.08, ["gold", "rose", "light"][i % 3]); } }
        "elder" | "elder up" => {
            let up = k == "elder up";
            solid_block(#{ y: 1.0, w: 1.7, h: 2.1, d: 1.3, round: 0.5, tilt: -7, color: "pebble2", look: "rock" }); solid_block(#{ y: 1.62, z: 0.52, w: 1.5, h: 0.32, d: 0.5, round: 0.14, tilt: -7, color: "pebble", look: "rock" }); solid_block(#{ y: 1.2, z: 0.72, w: 0.42, h: 0.75, d: 0.42, round: 0.16, tilt: -14, color: "pebble", look: "rock" });
            for side in [-1, 1] { if up { solid_ball(#{ x: side * 0.44, y: 1.32, z: 0.66, w: 0.34, h: 0.3, d: 0.2, color: "lampglow", look: "glow" }); } else { solid_block(#{ x: side * 0.44, y: 1.3, z: 0.7, w: 0.38, h: 0.07, d: 0.1, round: 0.03, roll: side * 8, color: "dark" }); } solid_ball(#{ x: side * 0.62, y: 2.0, z: 0.1, w: 0.7, h: 0.3, d: 0.8, color: "mossy", look: "grass" }); }
            solid_block(#{ y: 0.66, z: 0.72, w: if up { 0.5 } else { 0.4 }, h: if up { 0.16 } else { 0.07 }, d: 0.12, round: 0.03, color: "dark" }); for i in 0..5 { stone3(sin(i * 1.3) * 0.95, 0.1, cos(i * 1.3) * 0.8, 0.4, 0.3, "pebble", i); }
        }
        "page" => { solid_can(#{ y: 0.2, w: 0.34, h: 0.7, roll: 68, round: 0.12, color: "glassc", look: "jelly" }); solid_can(#{ x: 0.36, y: 0.34, w: 0.17, h: 0.24, roll: 68, round: 0.03, color: "driftwood2" }); solid_can(#{ x: -0.03, y: 0.21, w: 0.2, h: 0.5, roll: 68, color: "cream" }); }
        "note" => { log(0, 0.45, 0, 0.12, 0.9, "driftwood", 0, 0); solid_block(#{ y: 0.95, z: 0.05, w: 0.7, h: 0.55, d: 0.06, round: 0.02, tilt: -14, color: "cream" }); for i in 0..3 { solid_block(#{ y: 1.08 - i * 0.12, z: 0.1 + i * 0.03, w: 0.46 - (i % 2) * 0.1, h: 0.035, d: 0.03, tilt: -14, color: "ink" }); } }
        "dig" => { for i in [-1, 1] { solid_block(#{ y: 0.08, w: 1.25, h: 0.08, d: 0.24, turn: i * 42, round: 0.04, color: "red" }); } ba(0.75, 0.02, 0.4, 0.5, 0.3, "sandrock"); }
        "boat" => { for i in 0..9 { let p = (i - 4) / 4.0; let w = 1.5 * sqrt(1.06 - p * p); wd(0, 0.28 + p * p * 0.28, p * 1.5, w, 0.42, 0.4, if i % 2 == 0 { "hull" } else { "hull2" }, 0); } wd(0, 0.55, 0.2, 1.2, 0.08, 0.36, "driftwood2", 0); log(0, 1.5, -0.35, 0.12, 2.3, "driftwood", 0, 0); solid_block(#{ x: 0.52, y: 1.75, z: -0.35, w: 0.95, h: 1.35, d: 0.05, round: 0.03, color: "sail" }); solid_block(#{ x: 0.52, y: 1.55, z: -0.32, w: 0.95, h: 0.2, d: 0.05, color: "hero" }); }
        "wreck" => { for i in 0..5 { let p = i / 4.0; log(-0.75 + p * 0.2, 0.5, -1.2 + i * 0.6, 0.15, 1.5, "driftwood", 0, 28); log(0.8 - p * 0.2, 0.42, -1.2 + i * 0.6, 0.15, 1.2, "driftwood2", 0, -34); } for i in 0..4 { wd(-0.95, 0.25 + i * 0.27, 0, 0.1, 0.24, 2.8 - i * 0.35, if i % 2 == 0 { "hull" } else { "hull2" }, 0); } wd(0, 0.06, 0, 1.3, 0.16, 2.9, "driftwood2", 0); log(0.4, 0.9, 0.2, 0.15, 2.6, "driftwood", 30, 52); solid_block(#{ x: 1.0, y: 0.55, z: 0.7, w: 1.1, h: 0.04, d: 0.8, roll: 30, turn: 25, round: 0.01, color: "sail" }); }
        "hut" => { solid_can(#{ y: 0.85, w: 3.4, h: 1.8, top: 0.95, round: 0.05, color: "plaster" }); for i in 0..9 { let q = i * 0.698; log(sin(q) * 1.68, 0.85, cos(q) * 1.68, 0.17, 1.8, "driftwood", 0, 0); } solid_can(#{ y: 2.45, w: 4.6, h: 1.6, top: 0.12, round: 0.06, color: "thatch" }); for r in 0..2 { for i in 0..12 { let q = i * 0.5236 + r * 0.26; frond(sin(q) * (1.0 - r * 0.6), 2.5 + r * 0.55, cos(q) * (1.0 - r * 0.6), 1.55, 0.55, q, 1.05, if i % 2 == 0 { "thatch" } else { "thatch2" }); } } solid_block(#{ y: 0.7, z: 1.68, w: 0.95, h: 1.4, d: 0.12, round: 0.05, color: "driftwood2", look: "wood" }); ba(0.3, 0.7, 1.77, 0.12, 0.12, "gold"); for k in [-1.05, 1.05] { solid_can(#{ x: k, y: 1.05, z: 1.33, w: 0.5, h: 0.1, tilt: 90, turn: k * 38, color: "glassc" }); } log(1.9, 0.6, 1.0, 0.1, 1.2, "driftwood", 0, 0); ba(1.9, 1.3, 1.0, 0.3, 0.34, "glassc"); }
        "tower" => {
            let big = t.big ?? false; let s = if big { 1.0 } else { 0.6 };
            solid_can(#{ y: 0.25 * s, w: 4.0 * s, h: 0.6 * s, top: 0.92, round: 0.1, color: "pebble", look: "stone" });
            for i in 0..5 { solid_can(#{ y: (1.15 + i * 1.25) * s, w: (2.7 - i * 0.27) * s, h: 1.27 * s, top: 0.9, round: 0.02, color: if i % 2 == 0 { "light" } else if big { "hero" } else { "rose" } }); }
            solid_can(#{ y: 6.95 * s, w: 2.3 * s, h: 0.2 * s, round: 0.05, color: "iron" }); for i in 0..10 { cn(sin(i * 0.628) * 1.05 * s, 7.25 * s, cos(i * 0.628) * 1.05 * s, 0.07 * s, 0.5 * s, "iron"); } solid_can(#{ y: 7.52 * s, w: 2.2 * s, h: 0.07 * s, color: "iron" });
            for i in 0..6 { cn(sin(i * 1.047) * 0.62 * s, 7.65 * s, cos(i * 1.047) * 0.62 * s, 0.09 * s, 1.3 * s, "iron"); }
            solid_can(#{ y: 8.7 * s, w: 1.8 * s, h: 0.9 * s, top: 0.1, round: 0.04, color: if big { "hero" } else { "rose" } }); ba(0, 9.2 * s, 0, 0.26 * s, 0.26 * s, "gold");
            solid_block(#{ y: 0.95 * s, z: 1.28 * s, w: 0.8 * s, h: 1.3 * s, d: 0.2 * s, round: 0.08, color: "driftwood2", look: "wood" }); solid_block(#{ y: 0.42 * s, z: 1.42 * s, w: 0.5 * s, h: 0.16 * s, d: 0.12 * s, round: 0.05, color: "dark" });
            for i in 0..3 { solid_block(#{ y: (2.5 + i * 1.35) * s, z: (1.16 - i * 0.14) * s, w: 0.36 * s, h: 0.5 * s, d: 0.12 * s, round: 0.06, color: "iron" }); }
        }
        "door" => { for side in [-1, 1] { for i in 0..4 { stone3(side * (1.25 - i * 0.08), 0.35 + i * 0.62, 0, 1.0, 0.95, if i % 2 == 0 { "caverock2" } else { "rock" }, i + side); } } for i in 0..4 { stone3((i - 1.5) * 0.66, 2.75 + if i == 1 || i == 2 { 0.16 } else { 0.0 }, 0, 1.05, 0.9, "caverock2", i + 4); } solid_ball(#{ y: 1.05, z: -0.2, w: 2.0, h: 2.9, d: 0.5, color: "dark" }); for i in 0..5 { frond((i - 2) * 0.5, 2.7, 0.4, 0.8, 0.24, (i - 2) * 0.3, 1.2, "vine2"); } }
        "crack" => { for side in [-1, 1] { stone3(side * 0.66, 0.65, 0, 1.0, 1.8, "rock", side + 2); stone3(side * 0.52, 1.6, 0, 0.8, 0.95, "rock", side + 4); } solid_ball(#{ y: 0.75, z: 0.12, w: 0.42, h: 1.6, d: 0.5, color: "dark" }); }
        "bramble" => { for i in 0..15 { let q = i * 0.9; solid_stalk(#{ x: sin(q) * (0.35 + (i % 4) * 0.25), z: cos(q) * (0.3 + (i % 3) * 0.28), w: 0.16, h: 1.1 + (i % 3) * 0.35, top: 0.3, lean_x: sin(q * 2.3) * 0.7, lean_z: cos(q * 2.3) * 0.7, color: if i % 3 == 0 { "thorn2" } else { "thorn" } }); } for i in 0..9 { ba(sin(i * 0.7) * 0.8, 0.35 + (i % 4) * 0.27, cos(i * 0.7) * 0.7, 0.26, 0.22, if i % 3 == 0 { "rose" } else { "thornleaf" }); } }
        "ice" => { for i in 0..7 { solid_can(#{ x: sin(i * 0.9) * 0.55, y: 0.75 + (i % 3) * 0.2, z: cos(i * 0.9) * 0.45, w: 0.95, h: 1.7 + (i % 3) * 0.4, top: 0.45, sides: 6, roll: sin(i * 0.9) * -9, color: if i % 2 == 0 { fade("icec", 0.72) } else { fade("light", 0.7) }, look: "jelly" }); } }
        "sing" => { for i in 0..11 { let q = i * 0.571; let h = 1.5 + (i % 4) * 0.4; solid_can(#{ x: sin(q) * (0.7 + (i % 2) * 0.9), y: h / 2.0 - 0.1, z: cos(q) * (0.5 + (i % 2) * 0.7), w: 0.62, h: h, top: 0.3, sides: 6, roll: sin(q) * -10, tilt: cos(q) * 8, color: ["gem", "violet", "gem2"][i % 3], look: if i % 3 == 0 { "glow" } else { "jelly" } }); } }
        "bud" => { solid_stalk(#{ w: 0.13, h: 0.8, top: 0.7, lean_x: 0.2, color: "stem" }); frond(0, 0.1, 0, 0.7, 0.34, 1.0, 0.1, "leaves2"); frond(0, 0.1, 0, 0.7, 0.34, 4.0, 0.1, "leaves"); for i in 0..5 { solid_ball(#{ x: 0.18 + sin(i * 1.257) * 0.12, y: 0.95, z: cos(i * 1.257) * 0.12, w: 0.3, h: 0.62, d: 0.3, color: if i % 2 == 0 { "violet" } else { "plumc" } }); } }
        "bloom" => { solid_stalk(#{ w: 0.13, h: 0.9, top: 0.7, lean_x: 0.1, color: "stem" }); frond(0, 0.1, 0, 0.7, 0.34, 1.0, 0.1, "leaves2"); frond(0, 0.1, 0, 0.7, 0.34, 4.0, 0.1, "leaves"); for i in 0..8 { let q = i * 0.785; solid_ball(#{ x: 0.1 + sin(q) * 0.42, y: 1.02, z: cos(q) * 0.42, w: 0.36, h: 0.13, d: 0.62, turn: q * deg(), tilt: -18, color: if i % 2 == 0 { "violet" } else { "light" } }); } lit3(0.1, 1.08, 0, 0.36, 0.26, "lampglow"); }
        "brazier" => { solid_can(#{ y: 0.3, w: 0.5, h: 0.6, top: 0.6, sides: 6, color: "iron" }); solid_can(#{ y: 0.68, w: 0.66, h: 0.3, top: 1.5, color: "iron" }); for i in 0..5 { ba(sin(i * 1.257) * 0.24, 0.84, cos(i * 1.257) * 0.24, 0.26, 0.18, "char"); } }
        "broken pier" => { for i in 0..4 { log([-1.0, 1.0, -1.0, 1.0][i], -0.1, [-1.6, -1.6, 1.6, 1.6][i], 0.2, 1.3, "driftwood", 0, 0); } wd(-0.5, 0.1, -1.5, 1.5, 0.12, 0.42, "driftwood2", 24); wd(0.4, -0.1, 0.6, 1.7, 0.12, 0.42, "driftwood", -38); wd(0.2, 0.2, 1.7, 1.8, 0.12, 0.42, "driftwood2", 8); }
        "mended pier" => { for i in 0..4 { log([-1.0, 1.0, -1.0, 1.0][i], 0.0, [-1.6, -1.6, 1.6, 1.6][i], 0.2, 1.3, "driftwood", 0, 0); } for i in 0..8 { wd(0, -0.5, -1.75 + i * 0.5, 2.2, 0.12, 0.44, if i % 2 == 0 { "driftwood" } else { "driftwood2" }, (i % 3 - 1) * 2); } }
        "broken stairs" => { for i in 0..3 { solid_block(#{ x: (i - 1) * 0.5, y: 0.15 + (i % 2) * 0.1, z: (i % 2) * 0.4, w: 0.8, h: 0.24, d: 0.5, round: 0.05, turn: i * 40, roll: i * 14, color: "pebble", look: "stone" }); } }
        "mended stairs" => { for i in 0..4 { solid_block(#{ x: 0, y: 0.14 + i * 0.24, z: 0.6 - i * 0.36, w: 1.2, h: 0.26 + i * 0.02, d: 0.44, round: 0.04, color: if i % 2 == 0 { "pebble" } else { "pebble2" }, look: "stone" }); } }
        "coals" => { for i in 0..9 { log(sin(i * 0.7) * 0.5, 0.15, cos(i * 0.7) * 0.42, 0.22, 1.0, "char", i * 40, 80); } }
        "spring" => { for i in 0..11 { let q = i * 0.571; stone3(sin(q) * 1.65, 0.05, cos(q) * 1.4, 0.55 + (i % 3) * 0.12, 0.42, if i % 2 == 0 { "pebble" } else { "pebble2" }, i); } solid_ball(#{ x: 1.2, y: 0.2, z: -1.2, w: 0.5, h: 0.4, d: 0.5, color: "leaves" }); }
        "landing" => { for i in 0..3 { solid_can(#{ x: 0, y: 0.02, z: i * 0.5 - 0.5, w: 0.9, h: 0.12, round: 0.04, color: if i % 2 == 0 { "pebble" } else { "pebble2" }, look: "rock" }); } log(0.65, 0.6, 0, 0.12, 1.3, "driftwood", 0, 0); solid_ball(#{ x: 0.65, y: 1.3, z: 0, w: 0.5, h: 0.36, d: 0.2, color: "turtle" }); }
        "signpost" => { log(0, 0.6, 0, 0.13, 1.3, "driftwood", 0, 0); wd(0.12, 1.05, 0.08, 0.95, 0.3, 0.07, "driftwood2", 0); }
        _ => { cn(0, 0.2, 0, 0.5, 0.4, "pebble"); }
    }
    end_model(); name
}
fn draw_thing(i, t) {
    let y = t.y;
    if about(t.k) != () {
        if t.back > this.time { return; }
        item3(t.k, t.x, y + 0.02 + if t.k == "crystal" { 0.0 } else { abs(wave(1.4, t.x)) * 0.05 }, t.z, 1.0);
        return;
    }
    let open = t.open ?? false;
    if t.after != () { return; }
    switch t.k {
        "bud" => { solid_model(stand3(if open { "bloom" } else { "bud" }, t), #{ x: t.x, y: y, z: t.z, sway: 0.03 }); if !open { spark(t.x, y + 1.5, t.z); } }
        "elder" => { solid_model(stand3(if open { "elder up" } else { "elder" }, t), #{ x: t.x, y: y, z: t.z, turn: atan(60.0 - t.x, 70.0 - t.z) * 0.0 + t.n * 7 - 20 }); if !open { let up = y + 2.75 + wave(0.7, i) * 0.1; if t.want == "water" { solid_ball(#{ x: t.x, y: up, z: t.z, w: 0.36, h: 0.5, d: 0.36, color: "sea1", look: "jelly" }); } else { item3(switch t.want { "flame" => "pepper", "glow" => "glowcap", "tune" => "feather", _ => "coco" }, t.x, up - 0.2, t.z, 0.6); } } }
        "bottle" => { if this.bottle_in() { solid_model(stand3("page", t), #{ x: t.x, y: y, z: t.z, turn: 40 }); spark(t.x, y + 1.3, t.z); } }
        "brazier" => { solid_model(stand3("brazier", t), #{ x: t.x, y: y, z: t.z }); if open { fire3(t.x, y + 0.75, t.z, 1.1); } }
        "kid" => { if !open { solid_goo(#{ name: "kid " + i, x: t.x, y: y + abs(wave(3.0, i)) * 0.25, z: t.z, size: 0.5, color: "g_plip", mood: "worried", wears: ["sprout"], turn: wave(0.3, i) * 90.0 }); spark(t.x, y + 1.1, t.z); } }
        "climb" => { for k in 0..5 { let p = 0.15 + k * 0.17; let x = t.x + (t.to[0] - t.x) * p; let z = t.z + (t.to[1] - t.z) * p; solid_ball(#{ x: x + (k % 2 - 0.5) * 0.5, y: land_high("isle", x, z) + 0.1, z: z, size: 0.42, h: 0.3, color: "mintc" }); } }
        "mend" => { solid_model(stand3(if open { "mended " } else { "broken " } + t.look, t), #{ x: t.x, y: if t.look == "pier" { 0.42 } else { y }, z: t.z, turn: t.turn ?? 0 }); }
        "page" => { if (t.note ?? false) || !open { solid_model(stand3(if t.note ?? false { "note" } else { "page" }, t), #{ x: t.x, y: y, z: t.z, turn: t.turn ?? 0 }); if !this.pages.contains(t.n) { spark(t.x, y + 1.5, t.z); } } }
        "shard" => { if !open { let up = 0.75 + wave(1.3, i) * 0.12; solid_can(#{ x: t.x, y: y + up, z: t.z, w: 0.85, h: 0.95, top: 0.35, sides: 6, turn: this.time * 50.0 % 360.0, roll: 14, color: fade("lensc", 0.75), look: "jelly" }); spark(t.x, y + up + 0.75, t.z); solid_can(#{ x: t.x, y: y + 0.06, z: t.z, w: 1.1, h: 0.14, round: 0.05, color: "pebble2", look: "rock" }); } }
        "sing" => { let s = glide("gate " + this.isle + " " + i, if open { 0.0 } else { 1.0 }); if s > 0.04 { solid_model(stand3("sing", t), #{ x: t.x, y: y - (1.0 - s) * 1.6, z: t.z, size: 1.0 }); } }
        "dig" => { if open { ba(t.x, y - 0.02, t.z, 1.1, 0.16, "sandrock"); } else { solid_model(stand3("dig", t), #{ x: t.x, y: y, z: t.z }); } }
        "fire" => { solid_model(stand3("coals", t), #{ x: t.x, y: y, z: t.z }); if !open { for k in 0..4 { fire3(t.x + [-0.62, 0.62, 0.0, 0.05][k], y + 0.1, t.z + [0.0, 0.05, -0.5, 0.45][k], 1.45); } } else { for k in 0..2 { let up = (this.time * 0.3 + k * 0.5) % 1.0; solid_ball(#{ x: t.x + up * 0.3, y: y + 0.4 + up * 1.4, z: t.z, size: 0.3 + up * 0.5, color: fade("light", 0.45 * (1.0 - up)) }); } } }
        "ice" | "bramble" => { let s = glide("gate " + this.isle + " " + i, if open { 0.0 } else { 1.0 }); if s > 0.04 { solid_model(stand3(t.k, t), #{ x: t.x, y: y, z: t.z, size: s * (t.r / 1.15) }); } }
        "tower" => {
            solid_model(stand3("tower", t), #{ x: t.x, y: y, z: t.z });
            let s = if t.big ?? false { 1.0 } else { 0.6 }; let on = this.lit;
            solid_ball(#{ x: t.x, y: y + 7.65 * s, z: t.z, w: 1.0 * s, h: 1.15 * s, d: 1.0 * s, color: if on { "lampglow" } else { "iron" }, look: if on { "glow" } else { "plain" } });
            if on { for side in [0.0, 3.14159] { let q = this.time * 0.5 + side; solid_can(#{ x: t.x + sin(q) * 7.0 * s, y: y + 7.65 * s, z: t.z + cos(q) * 7.0 * s, w: 1.5 * s, h: 13.0 * s, top: 0.4, tilt: 90, turn: q * deg() + 180.0, color: fade("lampglow", 0.14 + 0.2 * this.night()) }); } }
        }
        "spring" => { if t.bare ?? false { return; } if (t.cave ?? false) || y > 0.0 - high_tide() - 0.1 { solid_can(#{ x: t.x, y: y + 0.12, z: t.z, w: 2.9, h: 0.16, color: "sea1", look: "water" }); } solid_model(stand3("spring", t), #{ x: t.x, y: max(y, 0.05), z: t.z }); }
        "landing" => { solid_model(stand3("landing", t), #{ x: t.x, y: y, z: t.z }); }
        "boat" => { if this.isle == 0 && !this.came { solid_model(stand3("wreck", t), #{ x: t.x, y: y, z: t.z, turn: 35 }); return; } solid_model(stand3("boat", t), #{ x: t.x, y: max(y, this.sea - 0.12) - 0.1 + if this.sea > y { wave(1.1, 2) * 0.06 } else { 0.0 }, z: t.z, turn: 28, roll: if this.sea > y { wave(0.8, 0) * 3.0 } else { 5.0 } }); }
        "door" => { solid_model(stand3("door", t), #{ x: t.x, y: y - 0.1, z: t.z - 0.4 }); if t.cave ?? false { if model("way out") { solid_block(#{ y: 1.25, w: 1.9, h: 2.5, d: 0.1, round: 0.04, color: "#9adcff", look: "glow" }); solid_ball(#{ x: 0.36, y: 1.95, z: 0.08, w: 0.42, h: 0.42, d: 0.06, color: "daylight", look: "glow" }); for i in 0..3 { solid_ball(#{ x: -0.5 + i * 0.24, y: 1.5 + (i % 2) * 0.09, z: 0.08, w: 0.44, h: 0.24, d: 0.06, color: "#ffffff", look: "glow" }); } solid_block(#{ y: 0.72, z: 0.08, w: 1.9, h: 0.44, d: 0.08, round: 0.02, color: "#3aa6e0", look: "glow" }); solid_ball(#{ y: 0.2, z: 0.16, w: 2.1, h: 0.9, d: 0.2, color: "#8fd65a", look: "grass" }); for s in [-1, 1] { solid_ball(#{ x: s * 0.62, y: 0.55, z: 0.24, w: 0.5, h: 0.5, d: 0.16, color: "#5fb84a", look: "grass" }); } end_model(); } solid_model("way out", #{ x: t.x, y: y - 0.1, z: t.z - 0.3 }); } }
        "crack" => { let away = atan(t.to[0] - t.x, t.to[1] - t.z); solid_model(stand3("crack", t), #{ x: t.x + sin(away) * 0.75, y: y - 0.1, z: t.z + cos(away) * 0.75, turn: away * deg() + 180.0 }); if t.lock != () { let s = glide("flower " + i, if open { 0.0 } else { 1.0 }); if s > 0.04 { solid_model(stand3("bud", t), #{ x: t.x + sin(away) * 0.3, y: y, z: t.z + cos(away) * 0.3, size: s * 1.7 }); } } }
        _ => { solid_model(stand3(t.k, t), #{ x: t.x, y: y, z: t.z, turn: t.turn ?? 0 }); }
    }
}
fn spark(x, y, z) { let s = 0.24 + abs(wave(2.4, x)) * 0.12; solid_star(#{ x: x, y: y + wave(1.2, z) * 0.08, z: z, w: s, h: s, d: 0.08, color: "gold", look: "glow" }); }

// Who lives here, each a goo with something of its own
fn folk3(k, name, x, y, z, turn, mood) {
    let a = content("folk")[k];
    solid_goo(#{ name: name, x: x, y: y + if k == "moth" { 0.45 + wave(1.8, x) * 0.12 } else { 0.0 }, z: z, w: a.w, h: a.h, size: a.w, turn: turn, color: a.color, eyes: a.eyes ?? "round", mood: mood, wears: a.wears, marks: a.marks ?? "", mark: a.mark ?? "light", glow: if k == "moth" { 0.7 } else { 0.0 } });
}

/* ---- The scene ---- */

fn set_camera() {
    if this.mode == "map" { let w = this.info.wide; let d = this.info.deep; camera(w / 2.0, w * 1.0, d * 0.5 + w * 0.6, w / 2.0, 0.0, d * 0.54, 45); return; }
    let cave = this.place == "cave"; let up = (if cave { 10.6 } else { 9.2 }) + (if this.tools.contains("spyglass") { 2.4 } else { 0.0 }); let back = if cave { 6.0 } else { 9.6 };
    camera(this.x - sin(this.yaw) * back, this.y + up, this.z + cos(this.yaw) * back, this.x + sin(this.yaw) * 1.2, this.y + 0.6, this.z - cos(this.yaw) * 1.2, 46);
}

fn draw_world() {
    this.ground();
    let cave = this.place == "cave"; let map = this.mode == "map";
    let c = this.hour(); let n = this.night();
    this.set_camera();
    if cave {
        sky("dark", "dark"); haze("caveair", 16.0, 34.0); // (A demo is filmed, and watched on a small screen, so its cave is a little less dark)
        sunlight(-0.3, 0.9, 0.3, if demo() { 0.6 } else { 0.25 });
        solid_land("cave");
        this.draw_dark(1.0);
    } else {
        sky(c[0], c[1]);
        if map { haze(c[1], 500.0, 900.0); } else { haze(c[1], 25.0, 58.0); }
        // (The moon stands far ahead, as moons do, so its light lies on the sea)
        let a = this.yaw - 0.35; let x = -0.62 + this.day * 1.2; let moon = if map { 0.0 } else { n };
        sunlight(x + (sin(a) * 0.95 - x) * moon, 0.86 - 0.4 * moon, 0.42 + (0.0 - cos(a) * 0.95 - 0.42) * moon, if map { max(c[3], 0.6) } else { c[3] });
        solid_land("isle");
        let w = this.info.wide; let d = this.info.deep;
        solid_block(#{ x: w / 2.0, y: -3.3, z: d / 2.0, w: w + 260, h: 0.5, d: d + 260, color: mix(c[2], "deep", 0.5) });
        solid_block(#{ x: w / 2.0, y: this.sea - 2.0, z: d / 2.0, w: w + 260, h: 4.0, d: d + 260, color: fade(c[2], 0.45), look: "water" });
        if n > 0.02 && !map { this.draw_dark(n); }
    }
    // Trees and stones, by the squares of the island that are in view
    if !cave {
        let ax = sin(this.yaw); let az = 0.0 - cos(this.yaw);
        for cx in 0..(this.info.wide / 20.0).to_int() + 1 { for cz in 0..(this.info.deep / 20.0).to_int() + 1 {
            if map { this.wood_far(cx, cz); continue; }
            let dx = (cx + 0.5) * 20.0 - this.x; let dz = (cz + 0.5) * 20.0 - this.z; let on = dx * ax + dz * az; let off = abs(dx * az - dz * ax);
            if on > -17.0 && on < 42.0 && off < 17.0 + max(on, 0.0) * 0.45 { this.wood_of(cx, cz); }
        } }
        if this.isle == 0 { this.draw_home(n); }
    }
    let all = if map { let l = []; for i in 0..this.things.len() { let t = this.things[i]; if about(t.k) == () && !(t.cave ?? false) { l.push(i); } } l } else { this.close };
    for i in all { this.draw_thing(i, this.things[i]); }
    if !cave { this.draw_camp(n); }
}
// The light of lamps, fires, and what glows, in the dark of the night or the cave
fn draw_dark(n) {
    let lamps = []; let cave = this.place == "cave";
    let ox = (this.x / 8.0).round() * 8.0; let oz = (this.z / 8.0).round() * 8.0;
    let near = |a, x, z| abs(a.x - x) < 26.0 && abs(a.z - z) < 26.0;
    let mine = if this.power == "glow" { 8.5 } else if this.power == "fire" || this.tools.contains("torch") { 6.0 } else if cave { 3.6 } else { 4.6 };
    if this.friends.contains("moth") { mine += 1.8; }
    if demo() && cave { mine += 3.0; }
    lamps.push([(this.x * 4.0).round() / 4.0, (this.z * 4.0).round() / 4.0, mine, if this.power == "glow" { "glowcap" } else { "myglow" }]);
    for i in this.close { let t = this.things[i]; if t.open ?? false { continue; } let far = switch t.k { "fire" => 6.0, "bud" => 2.0, "crystal" => 3.4, "glowcap" => 2.6, "shard" => 4.0, "door" => 4.0, "page" => 2.4, "flat" => 2.4, _ => 0.0 }; if t.back <= this.time && far > 0.0 { lamps.push([t.x, t.z, far, switch t.k { "fire" => "fire2", "crystal" => "gem2", "glowcap" => "glowcap", "shard" => "lensc", _ => "lamplight" }]); } }
    if !cave { for p in this.camp { if near.call(p, this.x, this.z) { let far = switch p.m.id { "campfire" => 9.0, "lantern" => 6.5, "torchpost" => 6.5, "tent" | "hut" => 4.0, _ => 0.0 }; if far > 0.0 { lamps.push([p.x, p.z, far, if p.m.id == "torchpost" { "gem2" } else { "warmglow" }]); } } } }
    else { for g in content("cave").glows { lamps.push([g[0], g[1], g[2], g[3]]); } }
    // (The lights the stone sleepers sang back wander over the island at night)
    if !cave && n > 0.3 && this.done.contains("elders") { for k in 0..5 { let q = this.time * 0.09 + k * 1.257; lamps.push([((ox + sin(q) * (9.0 + k)) * 3.0).round() / 3.0, ((oz - 6.0 + cos(q * 1.4 + k) * 10.0) * 3.0).round() / 3.0, 6.5, ["glowcap", "violet", "gem2", "rose", "glowcap"][k]]); } }
    dark(#{ color: if cave { "#3a3a66" } else { mix("#ffffff", "#8c9ce6", n) }, much: if cave { 0.95 } else { 0.22 + 0.3 * n }, wet: if cave { 0.5 } else { 0.1 }, x: ox - 32.0, z: oz - 32.0, wide: 64.0, deep: 64.0, lamps: lamps });
}

fn draw_camp(n) {
    for i in 0..this.camp.len() { let c = this.camp[i]; if this.mode != "map" && (abs(c.x - this.x) > 24.0 || abs(c.z - this.z) > 34.0) { continue; } draw_piece(c.m, c.x, c.y, c.z, c.turn, c.ripe <= this.time); }
    // Friends live by the fire
    if this.isle == 0 && this.camp.len() > 0 && this.mode != "map" {
        let p = this.camp_spot();
        if abs(p[0] - this.x) < 26.0 && abs(p[1] - this.z) < 30.0 { for i in 0..this.friends.len() { let k = this.friends[i]; let at = this.friend_at(i); if k == "moth" && !this.home_near() { continue; } let fun = (this.dance ?? 0.0) > this.time; folk3(k, "friend " + k, at[0], land_high("isle", at[0], at[1]) + if fun { abs(wave(1.6, i * 0.7)) * 0.45 } else { 0.0 }, at[1], if fun { this.time * 160.0 % 360.0 } else { (at[2] + 3.14159) * deg() + wave(0.4, i) * 30.0 }, if fun { "joy" } else if n > 0.6 && !this.home_near() { "asleep" } else if k == "crab" { "joy" } else { "happy" }); let w = content("folk")[k].wish; if w != () && this.done.contains("wish " + k) == false { spark(at[0], land_high("isle", at[0], at[1]) + 1.7, at[1]); } } }
    }
    for i in 0..this.folk.len() { let f = this.folk[i]; if this.friends.contains(f.k) || abs(f.x - this.x) > 24.0 || abs(f.z - this.z) > 30.0 || !this.about_now(f.k) { continue; } folk3(f.k, "folk " + f.k, f.x, max(f.y, 0.0) + if f.run > 0.0 { abs(wave(6.0, 0)) * 0.3 } else { 0.0 }, f.z, f.face * deg(), if f.run > 0.0 { "surprised" } else if f.trust > 0 { "happy" } else { "worried" }); if this.mode != "map" && f.run <= 0.0 { let likes = content("folk")[f.k].likes; item3(likes, f.x, f.y + 1.45 + wave(1.2, i) * 0.06, f.z, 0.45); } }
    if this.isle == 0 && this.came { let i = this.thing_named("boat", -1); let t = this.things[i]; if abs(t.x - this.x) < 26.0 { let p = content("people").linnet; let x = t.x + 2.6; let z = t.z - 1.6; solid_goo(#{ name: "linnet", x: x, y: land_high("isle", x, z), z: z, size: 1.05, turn: atan(this.x - x, this.z - z) * deg(), color: p.color, mood: "joy", wears: p.wears, eyes: p.eyes }); if this.whales && this.ended == "" { for k in 0..5 { let q = this.time * 0.16 + k * 1.257; whale3("whale " + k, this.x + sin(q) * (6.0 + k % 2 * 2.0), this.y + 4.2 + (k % 3) * 0.9 + wave(0.4, k) * 0.4, this.z - 7.0 + cos(q) * 4.0, [1.0, 0.55, 0.8, 0.42, 0.9][k], sin(q * 1.3) * 50.0 + 20.0); } } else if this.power != "fly" && (this.ended == "" || this.evening()) { whale3("whale", t.x + 5.0 + wave(0.3, 0) * 1.5, (if this.ended == "" { 4.6 } else { 2.6 }) + wave(0.5, 1) * 0.3, t.z - 5.0, 0.6, 24.0); } } }
}
// A moonwhale, which swims in the sky
fn whale3(name, x, y, z, s, turn) {
    solid_goo(#{ name: name, x: x, y: y, z: z, w: 2.6 * s, h: 1.9 * s, d: 3.6 * s, turn: turn, color: "whale", foot: 0, mood: "happy", marks: "freckles", mark: "#eaf6ff", glow: 0.75, wears: ["fish_tail"] });
    let a = turn / deg(); let flap = wave(0.9, s) * 18.0;
    for side in [-1, 1] { solid_ball(#{ x: x + cos(a) * side * 1.5 * s, y: y + 0.75 * s, z: z - sin(a) * side * 1.5 * s, w: 1.5 * s, h: 0.24 * s, d: 0.8 * s, turn: turn, roll: side * (16 + flap), color: "whale" }); }
}

// The waterfall, the volcano's smoke, fireflies, and what's left of the boat
fn draw_home(n) {
    let map = this.mode == "map";
    let f = content("falls");
    if map || abs(f.x - this.x) < 30.0 && abs(f.z - this.z) < 36.0 {
        let foot = this.sea + 0.02;
        solid_fall(#{ x: f.x, y: foot, z: f.z - 0.35, w: 2.8, h: f.top + 0.14 - foot, d: 6.6, out: 0.75, color: "fall", flow: this.time });
        // (Drops that jump up where it lands)
        if !map { for k in 0..14 { let up = (this.time * 1.1 + rnd(k, 7)) % 1.0; let n = (this.time * 1.1 + rnd(k, 7)).floor(); let a = rnd(k, n) * 6.283; let s = 0.05 + rnd(k, 5) * 0.06; solid_ball(#{ x: f.x + (rnd(k, 9) - 0.5) * 2.6 + sin(a) * up * 0.5, y: foot + 0.05 + (up - up * up) * (1.6 + rnd(k, 3) * 1.8), z: f.z + 0.6 + abs(cos(a)) * up * 0.7, size: s, color: "light", look: "glow" }); } }
    }
    if !map { for b in this.blooms ?? [] { if abs(b[0] - this.x) < 17.0 && abs(b[1] - this.z) < 21.0 { bloom3(b[0], b[1], b[2], n); } } }
    let v = content("volcano");
    if map || abs(v[0] - this.x) < 34.0 && abs(v[1] - this.z) < 46.0 { for k in 0..5 { let up = (this.time * 0.09 + k * 0.2) % 1.0; solid_ball(#{ x: v[0] + up * 2.4 + sin(k * 2.0) * 0.4, y: v[2] + 0.5 + up * 6.0, z: v[1], size: 1.0 + up * 2.4, color: fade("smoke", 0.6 * (1.0 - up)) }); } }
}
// What comes up behind whoever has moon seeds
fn bloom3(x, z, k, n) {
    let name = "bloomlet " + k; let c = ["glowcap", "gem2", "violet", "rose"][k];
    if model(name) { solid_stalk(#{ w: 0.05, h: 0.42, top: 0.7, lean_x: 0.15, color: "stem" }); for i in 0..5 { let q = i * 1.257; solid_ball(#{ x: 0.06 + sin(q) * 0.14, y: 0.46, z: cos(q) * 0.14, w: 0.2, h: 0.09, d: 0.2, color: c }); } ba(0.06, 0.5, 0, 0.13, 0.1, "gold"); end_model(); }
    let y = land_high("isle", x, z); solid_model(name, #{ x: x, y: y, z: z, turn: x * 90.0 % 360.0 });
    if n > 0.3 { solid_ball(#{ x: x + 0.06, y: y + 0.53, z: z, size: 0.13 * n, color: c, look: "glow" }); }
}
fn draw_flies(n) {
    if n < 0.4 || this.place != "isle" { return; }
    for k in 0..12 { let x = (this.x / 9.0).floor() * 9.0 + rnd(k, 2) * 20.0 - 6.0 + wave(0.3 + rnd(k, 4) * 0.3, k) * 1.4; let z = (this.z / 9.0).floor() * 9.0 + rnd(k, 3) * 20.0 - 9.0 + wave(0.36, k * 2) * 1.4; let y = land_high("isle", x, z); if y < 0.7 { continue; } let s = 0.1 + abs(wave(1.1 + rnd(k, 5), k)) * 0.09; solid_ball(#{ x: x, y: y + 0.9 + wave(0.6, k) * 0.4, z: z, size: s, color: "firefly", look: "glow" }); }
}

fn my_color() { switch this.power { "fire" => "red", "glow" => "glowcap", "grip" => "mintc", "float" => "plumc", _ => "hero" } }
fn draw_you() {
    let s = 1.0 + this.water * 0.09; let moving = this.pace > 0.5; let flat = 0.0;
    let hop = if moving { abs(sin(this.moved * 2.6)) * 0.13 } else { 0.0 };
    let w = s; let h = s; let tilt = 0.0; let up = 0.0;
    if this.squeeze != () && !(this.squeeze.up ?? false) { w = 0.42; h = 1.5; }
    else if this.look > 0.05 { let at = land_slope(this.on_place(), this.x, this.z); w = s * 1.15; h = s * 0.72; tilt = 0.0 - min(distance(0, 0, at[0], at[1]) * 22.0, 62.0); up = 0.1; }
    let mood = if this.mode == "sleep" || this.after == "asleep" { "asleep" } else if this.drift != () { "surprised" } else if this.grip < 0.35 { "worried" } else if this.flash > 0.3 { "joy" } else if this.rest < 0.2 { "sleepy" } else if this.next != () && this.lead { "joy" } else { "happy" };
    let wears = []; if this.tools.contains("flute") { wears.push("sprout"); } if this.ended != "" { wears.push("scarf"); } if (this.hat ?? "") != "" { wears = wears.filter(|w| w != "sprout"); wears.push(content("tools")[this.hat].wear); } if this.glide ?? false { wears.push("butterfly_wings"); }
    solid_goo(#{ name: "you", x: this.x, y: this.y + hop + up + if this.power == "float" { 0.25 + wave(1.6, 0) * 0.08 } else { 0.0 }, z: this.z, w: w, h: h, turn: this.face * deg(), tilt: tilt, color: glide_color(this.my_color()), mood: mood, wears: wears, glow: if this.power == "glow" { 1.0 } else if this.power == "fire" { 0.5 } else { 0.0 } });
    if this.power == "fly" { whale3("ride", this.x, this.y - 1.5, this.z, 0.75, this.face * deg()); }
    if this.water > 0 { for k in 0..this.water { let q = this.time * 1.4 + k * 6.283 / this.water; solid_ball(#{ x: this.x + sin(q) * 0.75, y: this.y + 1.05 + wave(1.5, k) * 0.08, z: this.z + cos(q) * 0.75, w: 0.17, h: 0.22, d: 0.17, color: "fall", look: "jelly" }); } }
    if this.power == "fire" { for k in 0..2 { let u = (this.time * 0.9 + k * 0.5) % 1.0; solid_ball(#{ x: this.x + sin(k * 3.0 + this.time) * 0.3, y: this.y + 1.0 + u * 0.7, z: this.z, size: 0.18 * (1.0 - u) + 0.03, color: "fire2", look: "glow" }); } }
    if this.friends.contains("moth") && !this.home_near() { let q = this.time * 0.7; folk3("moth", "friend moth", this.x + sin(q) * 1.3, this.y + 1.0, this.z + cos(q) * 1.1, q * deg() + 90.0, "happy"); }
    if this.mode == "put" && this.hold != () {
        let p = this.ahead(); let ok = this.can_put(); let y = this.high(p[0], p[1]);
        solid_can(#{ x: p[0], y: y + 0.05, z: p[1], w: 2.2, h: 0.06, color: fade(if ok { "good" } else { "bad" }, 0.5) });
        draw_piece(this.hold, p[0], y + 0.12 + abs(wave(1.6, 0)) * 0.1, p[1], this.spin, true);
    }
    // Where it's walking to, and the way to the next thing when it's led
    if this.path.len() > 0 { let k = 0; for p in this.path { if k > 9 { break; } let y = this.high(p[0], p[1]); let s = if k == this.path.len() - 1 { 0.42 } else { 0.2 }; solid_ball(#{ x: p[0], y: y + 0.32 + wave(1.8, k) * 0.08, z: p[1], w: s, h: s, d: s, color: "firefly", look: "glow" }); k += 1; } }
}
fn glide_color(c) { c }

/* ---- Pictures of things, in a box ---- */

fn icon(id, x, y, s) {
    let list = content("icons")[id];
    if list == () { sign("star", x, y, s, s, "gold"); return; }
    for b in list {
        let bx = x + b[1] * s; let by = y + b[2] * s; let w = b[3] * s; let h = b[4] * s;
        switch b[0] { "o" => { oval(bx, by, w, h, b[5]); } "r" => { if b.len() > 7 { rect(bx, by, w, h, b[6] * s, b[5], b[7]); } else { rect(bx, by, w, h, b[6] * s, b[5]); } } "t" => { triangle(bx, by, w, h, b[5]); } "g" => { ring(bx, by, w, h, b[6] * s, b[5]); } _ => { if b.len() > 6 { sign(b[0], bx, by, w, h, b[5], b[6]); } else { sign(b[0], bx, by, w, h, b[5]); } } }
    }
}
fn icon_made(m, x, y, s) {
    if m.id == "curio" { for i in 0..m.parts.len() { icon(m.parts[i], x + s * (0.02 + i * 0.44 * 2.0 / m.parts.len() * 0.75), y + s * [0.4, 0.06, 0.4][i], s * 0.55); } return; }
    if m.id == "pot" { icon("pot", x, y, s); icon(m.grows, x + s * 0.22, y - s * 0.02, s * 0.56); return; }
    icon(m.id, x, y, s);
}

/* ---- Over the scene ---- */

fn panel(x, y, w, h) { rect(x, y, w, h, 0.045, paint("shade")); rect(x + 0.01, y + 0.01, w - 0.02, h - 0.02, 0.038, "panel"); }
fn cross_button(b) { rect(b.x, b.y, b.w, b.h, 0.04, "red"); sign("cross", b.x + b.w / 2.0 - 0.027, b.y + b.h / 2.0 - 0.027, 0.054, 0.054, "light"); }

fn draw() {
    this.draw_world();
    this.draw_flies(this.night());
    if this.mode != "map" { this.draw_you(); }
    if this.raining() && this.mode != "map" { for k in 0..26 { let t = (this.time * 2.2 + rnd(k, 1)) % 1.0; let x = (rnd(k, 2) * 1.2 - t * 0.1) ; line(x, t * 1.7 - 0.1, x - 0.012, t * 1.7 - 0.035, 0.003, "#e4f2ff70"); } }
    if this.power == "" && this.place == "isle" && land_kind("isle", this.x, this.z) == "snow" { for k in 0..16 { let t = (this.time * 0.22 + rnd(k, 7)) % 1.0; plain_oval(rnd(k, 8) + wave(0.5, k) * 0.03, t * 1.7 - 0.05, 0.014, 0.014, "#ffffffc0"); } }
    if this.fade > 0.01 { rect(-1.6, -0.6, 4.2, 2.8, 0.0, fade("night1", min(this.fade, 1.0))); if this.mode == "sleep" { for k in 0..3 { text("z", 0.44 + k * 0.06, 0.78 - k * 0.07 + wave(1.0, k) * 0.01, 0.07 + k * 0.02, fade("light", min(this.fade, 1.0))); } } }
    if this.talking() { this.draw_talk(); return; }
    switch this.mode {
        "walk" | "put" => { this.draw_hud(); }
        "stone" => { this.draw_stone(); }
        "bag" => { this.draw_bag(); }
        "map" => { this.draw_chart(); }
        "sail" | "ride" => { this.draw_sail(); }
        "ending" => { panel(0.05, 0.62, 0.9, 0.57); text("What now?", 0.5, 0.71, 0.07, "ink"); text_box("Linnet's boat has room for you. The island does too. You can go on playing either way.", 0.11, 0.76, 0.78, 0.2, 0.046, "soft"); let s = this.spots(); draw_button(s[0], "Sail home", "button", true); draw_button(s[1], "Stay here", "good", true); }
        "reply" => { let q = content("replies")[this.moss - 1]; panel(0.05, 0.68, 0.9, 0.57); text("What will you write back?", 0.5, 0.785, 0.055, "ink"); let s = this.spots(); for i in 0..2 { draw_button(s[i], q[i], if i == 0 { "button" } else { "button2" }, true); } }
        "ended" => { this.draw_ended(); }
        _ => {}
    }
    // (Under the badge of a power, when there is one)
    this.draw_note(if this.left > 0.0 { 0.29 } else { 0.24 });
}

fn draw_hud() {
    let n = this.next;
    // What to do next, with pictures of what it takes
    if n != () {
        rect(0.02, 0.02, 0.7, 0.115, 0.05, paint("shade"));
        rect(0.03, 0.03, 0.095, 0.095, 0.04, "panel"); icon(n.icon, 0.037, 0.037, 0.081);
        let parts = n.parts;
        if parts == () { text_box(named(n.says), 0.137, 0.028, 0.5, 0.1, 0.042, "light"); }
        else { text_box(named(n.says), 0.137, 0.025, 0.5, 0.058, 0.036, "light"); let need = #{}; for i in 0..parts.len() { let p = parts[i]; need[p] = (need[p] ?? 0) + 1; let has = this.count(p) >= need[p]; let x = 0.15 + i * 0.075; icon(p, x, 0.08, 0.048); if has { sign("check", x + 0.03, 0.094, 0.034, 0.034, "good"); } } }
        // (It leads the way)
        let on = this.lead; sign("arrow", 0.65, 0.052, 0.05, 0.05, if on { "gold" } else { "light" });
    }
    let s = this.spots();
    for b in s {
        switch b.id {
            "map" => { draw_map_button(b); }
            "left" => { rect(b.x, b.y, b.w, b.h, 0.04, fade("shadow", 0.45)); sign("arrow", b.x + 0.02, b.y + 0.024, 0.05, 0.05, "light", 180); }
            "right" => { rect(b.x, b.y, b.w, b.h, 0.04, fade("shadow", 0.45)); sign("arrow", b.x + 0.02, b.y + 0.024, 0.05, 0.05, "light"); }
            "bag" => { rect(b.x, b.y, b.w, b.h, 0.05, "button2"); icon("bag", b.x + 0.022, b.y + 0.02, 0.106); if this.pieces.len() > 0 { oval(b.x + 0.1, b.y - 0.015, 0.062, 0.062, "red"); text("" + this.pieces.len(), b.x + 0.131, b.y + 0.017, 0.042, "light"); } }
            "do" => { let d = this.deed(); if d != () { oval(b.x, b.y, b.w, b.h, "button"); sign(d.sign, b.x + 0.063, b.y + 0.03, 0.094, 0.094, "light"); text(d.says, b.x + b.w / 2.0, b.y + 0.162, fits(d.says, 0.19, 0.045), "light"); } }
            "spin" => { rect(b.x, b.y, b.w, b.h, 0.05, "button2"); ring(b.x + 0.045, b.y + 0.02, 0.08, 0.08, 0.014, "light"); sign("arrow", b.x + 0.1, b.y + 0.04, 0.045, 0.045, "light", 150); text("Turn", b.x + b.w / 2.0, b.y + 0.13, 0.042, "light"); }
            "keep" => { draw_button(b, "Not now", "off", true); }
            "up" => { draw_button(b, "Take up", "button2", true); }
            _ => {}
        }
    }
    // The time of day, and which way the tide is going
    let x = 0.735; rect(x, 0.02, 0.125, 0.115, 0.045, paint("shade"));
    if this.dark_now() { sign("moon", x + 0.038, 0.028, 0.05, 0.05, "lampglow"); } else { sign("sun", x + 0.036, 0.026, 0.054, 0.054, "gold"); }
    let up = cos(this.time * 0.0449 + 2.2) > 0.0;
    rect(x + 0.02, 0.088, 0.085, 0.034, 0.014, "deep"); let full = 0.085 * (this.sea + 0.42) / 0.84; if full > 0.014 { rect(x + 0.02, 0.088, full, 0.034, 0.014, "sea1"); } sign("arrow", x + 0.05, 0.092, 0.025, 0.025, "light", if up { 270 } else { 90 });
    // A power from food, or how long a climb can still last
    if this.left > 0.0 { let a = content("powers")[this.power]; badge(a.sign, this.my_color(), a.name, 0.02, 0.148, 0.34); bar(this.left / 120.0, 0.03, 0.238, 0.32, 0.03, this.my_color()); }
    if this.grip < 0.98 { bar(this.grip, 0.38, 0.62, 0.24, 0.04, if this.grip > 0.35 { "good" } else { "bad" }); }
    if this.rest < 0.25 || (this.dark_now() && this.rest < 0.5) { sign("moon", 0.885, 0.15, 0.05, 0.05, if this.rest < 0.12 { "red" } else { "lampglow" }); text("Sleepy", 0.91, 0.222, 0.034, "light"); }
    if this.mode == "put" { let ok = this.can_put(); hint(if ok { named("Walk to where you want it") } else { "Not here" }, 1.24); }
    else if this.stick == () && this.moved < 6.0 && this.path.len() == 0 { draw_stick_hint(0.42, 1.4); hint("Slide to walk, or tap a place", 1.18); }
    this.draw_stick();
}

// A thing in a tile, with how many there are
fn draw_tile(t, id, n, color) { rect(t.x, t.y, t.w, t.h, 0.035, color); icon(id, t.x + t.w * 0.17, t.y + 0.014, t.w * 0.66); text(what_is(id).name, t.x + t.w / 2.0, t.y + t.h - 0.032, fits(what_is(id).name, t.w - 0.012, 0.036), "ink"); if n > 0 { rect(t.x + t.w - 0.062, t.y + 0.004, 0.058, 0.044, 0.02, "ink"); text("" + n, t.x + t.w - 0.033, t.y + 0.027, 0.036, "light"); } }

fn draw_stone() {
    panel(0.02, 0.13, 0.96, 1.45); cross_button(closer());
    if this.show != () {
        let m = this.show; let p = grow("made " + this.made);
        text(named("You made"), 0.5, 0.27, 0.05, "soft"); let name = name_made(m); text(name, 0.5, 0.36, fits(name, 0.84, 0.085), "ink");
        for k in 0..8 { let q = k * 0.785 + this.tick * 0.6; sign("star", 0.5 + sin(q) * 0.31 - 0.03, 0.72 + cos(q) * 0.25 - 0.03, 0.06, 0.06, fade("gold", 0.8)); }
        oval(0.27, 0.49, 0.46, 0.46, "tile"); icon_made(m, 0.5 - 0.17 * p, 0.72 - 0.17 * p, 0.34 * p);
        let says = if m.id == "curio" { "An odd little thing. It would look nice at camp." } else if m.id == "pot" { "Put it down at camp, and it grows more. Water makes it quicker." } else { what_is(m.id).says };
        text_box(named(says), 0.1, 1.02, 0.8, 0.18, 0.05, "ink");
        draw_button(#{ x: 0.2, y: 1.3, w: 0.6, h: 0.14 }, "Nice!");
        return;
    }
    text("What goes together?", 0.5, 0.2, 0.055, "ink");
    text("Put two or three things on the stone.", 0.5, 0.265, 0.037, "soft");
    // The stone
    oval(0.1, 0.36, 0.8, 0.34, "slab"); oval(0.12, 0.345, 0.76, 0.31, "slabtop");
    for i in 0..3 { let x = 0.19 + i * 0.215; if i < this.slab.len() { rect(x, 0.43, 0.19, 0.19, 0.05, "tile"); icon(this.slab[i], x + 0.025, 0.455, 0.14); } else { dent(x, 0.43, 0.19, 0.19, 0.05, "slab"); } }
    if this.slab.len() > 1 {
        let m = makes(this.slab); let known = this.book.contains(m.key);
        draw_button(#{ x: 0.2, y: 0.72, w: 0.6, h: 0.13 }, if known { "Make " + name_made(m).to_lower() } else { "Make it" });
    } else { text(if this.slab.len() == 0 { "Tap something below" } else { "And one more?" }, 0.5, 0.785, 0.045, "soft"); }
    let have = this.carried();
    if have.len() == 0 { text_box(named("Your bag is empty. Walk over things to pick them up."), 0.12, 1.0, 0.76, 0.2, 0.05, "soft"); }
    for i in 0..have.len() { let used = 0; for s in this.slab { if s == have[i] { used += 1; } } draw_tile(tile(i, 0.94), have[i], this.count(have[i]) - used, if used > 0 { "tileon" } else { "tile" }); }
}

fn draw_bag() {
    panel(0.02, 0.02, 0.96, 1.56); cross_button(closer());
    text([named("Your things"), "To put down", "Found " + this.book.len() + " of " + book_keys().len(), "Stories and letters"][this.page], 0.44, 0.075, 0.058, "ink");
    for t in tabs() { let on = t.id == "tab " + this.page; rect(t.x, t.y, t.w, t.h, 0.03, if on { "button" } else { "tile" }); text(t.label, t.x + t.w / 2.0, t.y + 0.046, 0.042, if on { "light" } else { "ink" }); }
    switch this.page {
        0 => {
            let have = this.carried(); for i in 0..have.len() { draw_tile(tile(i, 0.27), have[i], this.count(have[i]), if about(have[i]).food == () { "tile" } else { "tilefood" }); if about(have[i]).food != () { let t = tile(i, 0.27); sign("heart", t.x + 0.008, t.y + 0.008, 0.034, 0.034, "rose"); } }
            if have.len() == 0 { text_box("Nothing yet. Walk over things to pick them up.", 0.12, 0.4, 0.76, 0.2, 0.05, "soft"); }
            else { text("Tap food to eat it.", 0.5, 1.105, 0.036, "soft"); }
            // Tools, which are never used up
            if this.tools.len() == 0 { text("No tools yet. A shell and some wood make one.", 0.5, 1.25, 0.038, "ink"); }
            for i in 0..this.tools.len() { let t = tool_tile(i); let id = this.tools[i]; rect(t.x, t.y, t.w, t.h, 0.025, if this.hat == id { "tileon" } else { "tile" }); icon(id, t.x + 0.011, t.y + 0.011, 0.074); }
            text_left("Fed", 0.06, 1.42, 0.038, "soft"); bar(this.fed, 0.15, 1.4, 0.3, 0.04, "sunfruit"); text_left("Rested", 0.5, 1.42, 0.038, "soft"); bar(this.rest, 0.64, 1.4, 0.3, 0.04, "whale"); text(named("Both make you quicker. Neither can hurt you."), 0.5, 1.5, 0.034, "soft");
        }
        1 => {
            if this.pieces.len() == 0 { text_box("Make something on a flat stone, and put it down wherever you like.", 0.12, 0.4, 0.76, 0.24, 0.05, "soft"); }
            for i in 0..min(this.pieces.len(), 12) { let y = 0.27 + (i / 2) * 0.2; let x = 0.045 + (i % 2) * 0.465; let m = this.pieces[i]; rect(x, y, 0.45, 0.185, 0.035, "tile"); icon_made(m, x + 0.1, y + 0.012, 0.115); let name = name_made(m); text(name, x + 0.16, y + 0.153, fits(name, 0.3, 0.036), "ink"); rect(x + 0.33, y + 0.03, 0.11, 0.125, 0.03, "button2"); sign("cross", x + 0.367, y + 0.045, 0.036, 0.036, "light"); text("Apart", x + 0.385, y + 0.125, 0.032, "light"); }
            text(if this.pieces.len() > 12 { "And " + (this.pieces.len() - 12) + " more" } else { "Apart gives back what it's made of." }, 0.5, 1.51, 0.036, "soft");
        }
        2 => {
            let keys = book_keys(); let s = this.spots();
            for i in 0..keys.len() { let t = recipe_tile(i); let on = this.book.contains(keys[i]); rect(t.x, t.y, t.w, t.h, 0.028, if on { "tile" } else { "tiledim" }); if on { icon(content("recipes")[keys[i]], t.x + 0.017, t.y + 0.016, 0.09); } else { text("?", t.x + t.w / 2.0, t.y + 0.062, 0.064, "soft"); } }
            if this.show != () { let m = this.show; let part = m.key.split("+"); rect(0.045, 1.34, 0.91, 0.2, 0.04, "tile"); icon(m.id, 0.07, 1.36, 0.15); text_left(what_is(m.id).name, 0.25, 1.39, 0.052, "ink"); for i in 0..part.len() { icon(part[i], 0.25 + i * 0.12, 1.43, 0.085); } }
            else { text_box("Tap a ? for a hint. Any two or three things make something.", 0.08, 1.36, 0.84, 0.15, 0.042, "soft"); }
        }
        _ => {
            let l = this.stories(); let many = min(l.len(), 4);
            for i in 0..many { let y = 0.265 + i * 0.105; let on = this.side == l[i].id; rect(0.05, y, 0.9, 0.097, 0.03, if on { "tileon" } else { "tile" }); icon(l[i].icon, 0.065, y + 0.011, 0.075); text_left(l[i].says, 0.16, y + 0.05, fits(l[i].says, 0.68, 0.043), "ink"); if on { sign("check", 0.875, y + 0.025, 0.05, 0.05, "good"); } else { sign("arrow", 0.875, y + 0.025, 0.05, 0.05, "button"); } }
            if many == 0 { text_box("Little stories turn up here: friends' wishes, clues, and other odd things.", 0.12, 0.36, 0.76, 0.24, 0.045, "soft"); }
            text(if many == 0 { "" } else if this.side != "" { "Tap it again to go back to the big story" } else { "Tap one, and the words at the top lead you there" }, 0.5, 0.715, 0.034, "soft");
            if this.pages.len() == 0 { text_box("Somebody lived here before you. Look for letters.", 0.12, 0.95, 0.76, 0.24, 0.05, "soft"); }
            for i in 0..this.pages.len() { let t = letter_tile(i); rect(t.x, t.y, t.w, t.h, 0.025, "tile"); icon("page", t.x + 0.01, t.y + 0.012, 0.066); let words = content("titles")[this.pages[i]]; text_left(words, t.x + 0.085, t.y + 0.046, fits(words, 0.35, 0.036), "ink"); }
        }
    }
}

fn draw_chart() {
    let s = closer(); cross_button(s);
    rect(0.02, 0.025, 0.8, 0.09, 0.04, paint("shade")); text(this.info.name, 0.42, 0.072, 0.052, "light");
    let pin = |x, z, h| on_screen(x, h, z);
    for c in this.camp { if c.m.id == "campfire" { let p = pin.call(c.x, c.z, c.y); if p != () { oval(p.x - 0.03, p.y - 0.07, 0.06, 0.06, "light"); icon("campfire", p.x - 0.024, p.y - 0.064, 0.048); } break; } }
    for t in this.things { if t.k == "flat" { let p = pin.call(t.x, t.z, t.y); if p != () { oval(p.x - 0.022, p.y - 0.022, 0.044, 0.044, "slabtop"); sign("star", p.x - 0.014, p.y - 0.014, 0.028, 0.028, "gold"); } } }
    let n = this.next;
    if n != () && n.job != "place" && !(n.cave ?? false) { let p = pin.call(n.x, n.z, land_high("isle", n.x, n.z)); if p != () { let b = wave(1.6, 0) * 0.008; oval(p.x - 0.045, p.y - 0.11 + b, 0.09, 0.09, "gold"); icon(n.icon, p.x - 0.034, p.y - 0.099 + b, 0.068); triangle(p.x - 0.014, p.y - 0.026 + b, 0.028, 0.022, "gold"); } }
    let me = [this.x, this.z]; if this.place == "cave" { me = content("cave").shown; }
    let p = pin.call(me[0], me[1], land_high("isle", me[0], me[1])); if p != () { goo(#{ name: "map you", x: p.x - 0.036, y: p.y - 0.06, size: 0.072, color: "hero" }); }
    if this.isle == 0 { for l in content("labels") { let p = pin.call(l[1], l[2], land_high("isle", l[1], l[2]) + 0.5); if p != () { let w = l[0].len() * 0.0165 + 0.03; let x = max(w / 2.0 + 0.01, min(p.x, 0.99 - w / 2.0)); rect(x - w / 2.0, p.y - 0.018, w, 0.038, 0.016, fade("shadow", 0.6)); text(l[0], x, p.y + 0.002, 0.03, "light"); } } }
    if n != () { rect(0.05, 1.45, 0.9, 0.1, 0.04, paint("shade")); text(named(n.says), 0.5, 1.502, fits(named(n.says), 0.84, 0.044), "light"); }
}

fn draw_sail() {
    panel(0.05, 0.36, 0.9, 0.86); let b = closer(); cross_button(b);
    let ride = this.mode == "ride";
    icon(if ride { "turtle" } else { "boat" }, 0.41, 0.4, 0.18);
    let s = this.spots();
    if s.len() < 2 { text_box(if this.isle == 0 { "The open sea. Nobody could find the way back without a light." } else { "Nobody leaves an island in the dark. Its lamp comes first." }, 0.14, 0.66, 0.72, 0.3, 0.052, "ink"); }
    for i in 1..s.len() { draw_button(s[i], s[i].label, if ride { if this.next != () && s[i].id == "shore " + (this.next.to ?? -1) { "button" } else { "button2" } } else if i == 1 { "button" } else { "good" }, true); }
    if !ride && this.won > 0 { text("Lamps you've lit: " + (this.won + 1), 0.5, 1.12, 0.045, "soft"); }
}

fn draw_ended() {
    let sail = this.ended == "sail";
    panel(0.05, 0.3, 0.9, 1.16);
    text(if sail { "Home again" } else { "Home, as it turns out" }, 0.5, 0.42, 0.075, "good");
    goo(#{ name: "end you", x: 0.2, y: 0.52, size: 0.28, color: "hero", mood: "joy" }); goo(#{ name: "end linnet", x: 0.52, y: 0.52, size: 0.28, color: content("people").linnet.color, mood: "joy", eyes: content("people").linnet.eyes });
    icon(if sail { "boat" } else { "campfire" }, 0.42, 0.72, 0.16);
    text_box(if sail { "Everybody wants to hear about the island. By spring you've promised to go back, so you do." } else { "Linnet moves back into the hut. You keep the camp, and you take turns with the lamp." }, 0.12, 0.93, 0.76, 0.22, 0.047, "ink");
    text(this.days + if this.days == 1 { " day, " } else { " days, " } + counted(this.book.len(), "thing") + " found, " + counted(this.friends.len(), "friend"), 0.5, 1.22, 0.04, "soft");
    draw_button(#{ x: 0.14, y: 1.3, w: 0.72, h: 0.13 }, "Go on playing");
}
