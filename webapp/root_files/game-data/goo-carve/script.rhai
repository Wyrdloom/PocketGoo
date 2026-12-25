// Goo Carve. A statue lies in a block of small stone cubes, and the numbers on the sides of the cubes say how many of each row
// belong to it. `cubes` has every cube, first along X, then Y, then Z: 0 is chipped away, 1 is stone, 2 is pinned to keep, and 3
// is one of the statue's that was chipped by mistake, which cracked and holds. `clues` has a number for each row, as cube_clues
// gives them, without those that aren't needed.
//
// A statue in `content` has w, h, and d, and `cubes`: a letter for the color of each, or a dot for stone to chip away. `eyes` are
// the middle between its eyes, X and Y from its left lower corner and Z of the side they're on, how large they are, and how far
// apart.

fn theme() { #{ button: "#ffb03a", button_ink: "#2b1c3f", panel: "#fff6e6", shade: "#1b1440c8", path: "#fff0c2", off: "#6f668c", closed: "#57508a", star: "#ffd34d", good: "#2f9e6a" } }
fn land_of(n) { if n > 40 { (n - 41) / 5 % 4 } else { (n - 1) / 10 } }

fn start(puzzle) {
    let game = #{
        v: 1, trek: new_trek(), told: [], talk: [], said: 0, quiet: 0.0, note: "", note_time: 0.0, taught: 0,
        time: 0.0, phase: "carve", wait: 0.0, w: 3, h: 3, d: 3, cubes: [], clues: [], wrong: 0, asked: 0, tool: "hammer", version: 1,
        yaw: -28.0, pitch: 22.0, push: [0.0, 0.0], zoom: 1.0, size: 1.0, mid: [0.0, 0.0, 0.0], to_size: 1.0, to_mid: [0.0, 0.0, 0.0], peel: #{ side: 2, out: 1, n: 0 },
        grab: "", last: [0.0, 0.0], down: [0.0, 0.0], held: 0.0, aim: (), pinch: 0.0, cursor: (), keys: false,
        falls: [], bits: [], help: (), shake_at: -1, shake_time: 0.0
    };
    game.trek.screen = "map";
    game.set_level(1);
    game.tell("start");
    game
}

/* ---- Levels ---- */

fn statue_of(n) { if n > 40 { make_level(n - 40) } else { content("hall" + land_of(n))[(n - 1) % 10] } }
fn journey() { let pages = []; for l in content("halls") { pages.push(l.name); } #{ pages: pages, each: 10, called: "Statue", wild: "Block", more: "More Blocks", daily: false } }
fn trek_names(page) { let all = []; for l in content("hall" + page) { all.push(l.title); } all }
fn begin(n) {
    this.set_level(n);
    if n % 10 == 1 && n > 10 && n < 41 { this.tell("hall" + land_of(n)); }
    if n == 41 { if !this.told.contains("end") { this.told.push("wild"); this.tell("end"); } else { this.tell("wild"); } }
}
fn how_big() { #{ wide: this.w, high: this.h, deep: this.d } }

fn is_kept(plan) { let all = []; for c in plan.cubes.split("") { if c != "" { all.push(if c == "." { 0 } else { 1 }); } } all }
fn set_level(n) {
    let plan = statue_of(n);
    this.w = plan.w; this.h = plan.h; this.d = plan.d;
    let kept = is_kept(plan);
    this.cubes = []; for c in kept { this.cubes.push(1); }
    // (The first ones keep most of their numbers, and later ones only a few more than they need)
    let spare = if n <= 3 { 1.0 } else { limit(0.8 - n * 0.016, 0.22, 0.8) };
    this.clues = cube_fewer(cube_clues(kept, this.how_big()), this.how_big(), spare, n * 31 + 7);
    this.phase = "carve"; this.wait = 0.0; this.wrong = 0; this.asked = 0; this.tool = "hammer"; this.version += 1;
    this.yaw = -28.0; this.pitch = 22.0; this.push = [0.0, 0.0]; this.zoom = 1.0; this.peel = #{ side: 2, out: 1, n: 0 };
    this.grab = ""; this.aim = (); this.cursor = (); this.falls = []; this.bits = []; this.help = (); this.shake_at = -1;
    this.measure(); this.size = this.to_size; this.mid = this.to_mid;
}

/* ---- Statues without end: a creature or a thing put together from chance ---- */

fn near_to(a, b) { if b <= a { a } else { a + random(b - a + 1) } }
fn new_grid(w, h, d) { let c = []; for i in 0..w * h * d { c.push("."); } #{ w: w, h: h, d: d, c: c } }
// Fills a box of cubes, and the same mirrored left to right
fn put(g, x0, y0, z0, x1, y1, z1, color) {
    for x in max(x0, 0)..min(x1 + 1, g.w) { for y in max(y0, 0)..min(y1 + 1, g.h) { for z in max(z0, 0)..min(z1 + 1, g.d) {
        g.c[x + g.w * (y + g.h * z)] = color; g.c[g.w - 1 - x + g.w * (y + g.h * z)] = color;
    } } }
    g
}
fn make(plan) {
    let big = limit(plan.size.round().to_int(), 5, 8);
    let colors = ["r", "g", "b", "y", "o", "p", "v", "t"]; let main = pick(colors); let other = pick(colors); if other == main { other = "w"; }
    let g = (); let eyes = []; let move = "hop";
    // (An even number across, so what's in the middle is two wide)
    let w = if big >= 7 { 6 } else { 4 }; let half = w / 2;
    switch plan.kind {
        "beast" => {
            let leg = near_to(1, 2); let body = near_to(1, 2); let neck = near_to(0, 1); let head = near_to(2, 3); let d = near_to(big - 1, big);
            let h = min(leg + body + neck + head + 1, 8);
            g = new_grid(w, h, d);
            g = put(g, 0, leg, 0, half - 1, leg + body - 1, d - 3, main);
            g = put(g, 0, 0, 0, 0, leg - 1, 0, main); g = put(g, 0, 0, d - 3, 0, leg - 1, d - 3, main);
            let y = leg + body - 1 + neck;
            g = put(g, half - 1, leg, d - 4, half - 1, y, d - 2, main);
            g = put(g, if w == 6 { 1 } else { 0 }, y, d - 3, half - 1, min(y + head - 1, h - 2), d - 1, main);
            // Ears, horns, or a mane
            let ears = random(3); let top = min(y + head - 1, h - 2);
            if ears == 0 { g = put(g, if w == 6 { 1 } else { 0 }, top + 1, d - 2, if w == 6 { 1 } else { 0 }, h - 1, d - 2, other); }
            else if ears == 1 { g = put(g, half - 1, top + 1, d - 3, half - 1, h - 1, d - 3, other); }
            else { g = put(g, 0, top, d - 2, 0, h - 1, d - 2, other); }
            if random(2) == 0 { g = put(g, half - 1, leg, 0, half - 1, leg, d - 3, other); } else { g = put(g, half - 1, leg + body - 1, 0, half - 1, leg + body, 0, other); }
            eyes = [half * 1.0, top + 0.5, d * 1.0, 0.8, 0.5]; move = pick(["wag", "hop", "sway"]);
        }
        "bird" => {
            let d = near_to(big - 2, big - 1); let body = near_to(2, 3); let head = 2;
            let h = min(body + head + 2, 8);
            g = new_grid(w, h, d);
            g = put(g, half - 1, 0, d / 2, half - 1, 0, d / 2 + 1, "o");
            g = put(g, 0, 1, 1, half - 1, body, d - 2, main); g = put(g, half - 1, 1, d - 2, half - 1, body, d - 2, other);
            g = put(g, 0, body, 0, half - 1, body, 1, main);
            g = put(g, if w == 6 { 1 } else { 0 }, body + 1, d - 4, half - 1, body + head, d - 2, main);
            g = put(g, half - 1, body + 1, d - 1, half - 1, body + 1, d - 1, "o");
            if h > body + head + 1 { g = put(g, half - 1, h - 1, d - 3 - random(2), half - 1, h - 1, d - 3, other); }
            eyes = [half * 1.0, body + 2.5, d - 1.0, 0.8, 0.5]; move = pick(["hop", "fly", "dance"]);
        }
        "fish" => {
            let d = big; let h = near_to(4, 6);
            g = new_grid(4, h, d);
            g = put(g, 0, 1, 3, 1, h - 2, d - 2, main); g = put(g, 1, 1, 2, 1, h - 2, d - 1, main);
            g = put(g, 1, h / 2, 1, 1, h / 2, 1, main); g = put(g, 1, 0, 0, 1, h - 1, 0, other); if h > 4 { g = put(g, 1, h / 2, 0, 1, h / 2, 0, "."); }
            g = put(g, 1, h - 1, 3, 1, h - 1, near_to(4, d - 2), other); let fin = random(4); if fin == 1 { g = put(g, 1, 0, 4, 1, 0, 4, other); } if fin == 2 { g = put(g, 1, 0, 3, 1, 0, d - 2, other); } if fin == 3 { g = put(g, 0, 0, 3, 0, 1, 3, other); }
            let stripe = near_to(3, d - 2); g = put(g, 0, 1, stripe, 1, h - 2, stripe, other);
            eyes = [2.0, h / 2 + 0.6, d * 1.0, 0.8, 0.5]; move = "swim";
        }
        "house" => {
            let floors = near_to(2, 4); let d = near_to(4, 6); let h = min(floors + half, 8);
            g = new_grid(w, h, d);
            g = put(g, 0, 0, 0, half - 1, floors - 1, d - 1, "w");
            for i in 0..h - floors { if i >= half { break; } g = put(g, i, floors + i, 0, half - 1, floors + i, d - 1, main); }
            g = put(g, half - 1, 0, d - 1, half - 1, 0, d - 1, ".");
            if random(2) == 0 { g = put(g, 0, 1, d - 2, 0, 1, d - 2, "y"); } else { g = put(g, 0, floors - 1, 0, half - 1, floors - 1, 0, other); }
            if random(2) == 0 { g = put(g, 0, floors, random(2), 0, min(floors + 1, h - 1), 1, other); }
            eyes = [half * 1.0, floors - 0.4, d * 1.0, 0.8, 0.5]; move = "hop";
        }
        "boat" => {
            let d = near_to(big - 1, big); let mast = near_to(3, 5); let h = min(2 + mast, 8);
            g = new_grid(w, h, d);
            g = put(g, 1, 0, 1, half - 1, 0, d - 2, main); g = put(g, 0, 1, 1, half - 1, 1, d - 2, main); g = put(g, half - 1, 1, 0, half - 1, 1, d - 1, main);
            let at = near_to(2, 3);
            if random(2) == 0 {
                g = put(g, half - 1, 2, at, half - 1, h - 1, at, "n");
                for y in 3..h { g = put(g, half - 1, y, at + 1, half - 1, y, min(at + h - y, d - 1), if y % 2 == 0 { other } else { "w" }); }
            } else {
                let deck = near_to(2, 3); g = put(g, 0, 2, 1, half - 1, deck, d - near_to(3, 4), "w"); g = put(g, half - 1, deck + 1, 1, half - 1, h - 1, 1 + random(2), other);
            }
            eyes = [half * 1.0, 1.5, d * 1.0, 0.62, 0.48]; move = "sail";
        }
        "bloom" => {
            let h = near_to(big - 1, big); let thick = random(2);
            g = new_grid(w, h, 4);
            g = put(g, half - 1, 0, 1, half - 1, h - 1, 2, "g"); g = put(g, half - 2, 0, 0, half - 1, 0, 3, "n");
            let leaf = near_to(1, h - 5); g = put(g, 0, leaf, 1 + random(2), half - 1, leaf, 2, "g");
            if h > 6 && random(2) == 0 { g = put(g, random(half), leaf + 1, 1, half - 1, leaf + 1, 1, "g"); }
            let petals = near_to(3, 4);
            g = put(g, 0, h - petals, 1 + thick, half - 1, h - 1, 2, main); g = put(g, half - 1, h - petals + 1, 3, half - 1, h - 2, 3, "y");
            if random(2) == 0 { g = put(g, 0, h - 1, 1, 0, h - 1, 2, "."); g = put(g, 0, h - petals, 1, 0, h - petals, 2, "."); }
            eyes = [half * 1.0, h - petals + 1.6, 4.0, 0.62, 0.5]; move = "sway";
        }
        "robot" => {
            let body = near_to(2, 3); let d = near_to(3, 4); let h = min(body + 5, 8); let top = h - 2;
            g = new_grid(6, h, d);
            g = put(g, 1, 0, 1, 1, 0, d - 1, "k"); g = put(g, 1, 1, 1, 2, body, d - 2, main); g = put(g, 2, body + 1, 1, 2, body + 1, 1, "k");
            g = put(g, 1, body + 2, 0, 2, top, d - 1, other);
            g = put(g, 0, near_to(1, 2), 1, 0, body, 1, "k"); g = put(g, if random(2) == 0 { 1 } else { 2 }, h - 1, 1, 2, h - 1, 1, main);
            eyes = [3.0, top - 0.3, d * 1.0, 0.85, 0.52]; move = "dance"; w = 6; half = 3;
        }
        _ => {
            // A goo: a dome with a wide foot
            let h = near_to(4, 6); let d = w;
            g = new_grid(w, h, d);
            g = put(g, 0, 0, 0, half - 1, 0, d - 1, main); g = put(g, 0, 0, 0, 0, 0, 0, "."); g = put(g, 0, 0, d - 1, 0, 0, d - 1, ".");
            g = put(g, if w == 6 { 1 } else { 0 }, 1, 1, half - 1, h - 2, d - 2, main); g = put(g, half - 1, 1, 0, half - 1, h - 3, d - 1, main);
            g = put(g, half - 1, h - 1, d / 2 - 1, half - 1, h - 1, d / 2, if random(2) == 0 { main } else { other });
            let arm = random(4);
            if arm == 1 { g = put(g, 0, 1, d / 2 - 1, 0, near_to(1, 2), d / 2, main); }
            if arm == 2 { g = put(g, 0, 1, d / 2, 0, h - 2, d / 2, other); }
            if arm == 3 { g = put(g, half - 1, 1, 0, half - 1, near_to(1, h - 2), 0, other); }
            if random(3) == 0 { g = put(g, 0, h - 2, d / 2 - 1, 0, h - 1, d / 2 - random(2), other); }
            eyes = [half * 1.0, h - 2.5, if h - 3 < h - 2 && 1.0 > 0.0 { d * 1.0 } else { d - 1.0 }, 0.9, 0.5]; move = "dance";
            if h < 5 { eyes[1] = 1.5; }
        }
    }
    if plan.hat == true && g.h < 8 && ["beast", "bird", "goo"].contains(plan.kind) {
        // A hat on whatever is highest, if there's room for its brim
        let tall = new_grid(g.w, g.h + 1, g.d);
        for z in 0..g.d { for y in 0..g.h { for x in 0..g.w { tall.c[x + g.w * (y + (g.h + 1) * z)] = g.c[x + g.w * (y + g.h * z)]; } } }
        let first = -1; for z in 0..g.d { if g.c[half - 1 + g.w * (g.h - 1 + g.h * z)] != "." { first = z; } }
        if first < 0 { return (); }
        g = put(tall, half - 1, tall.h - 1, first, half - 1, tall.h - 1, first, "r");
    }
    // It has to fill its block, hold together, have a side for its eyes, and be told from its numbers alone
    let kept = []; let much = 0; let least = [9, 9, 9]; let most = [0, 0, 0];
    for i in 0..g.c.len() {
        let on = g.c[i] != "."; kept.push(if on { 1 } else { 0 });
        if on { much += 1; let at = [i % g.w, i / g.w % g.h, i / g.w / g.h]; for k in 0..3 { least[k] = min(least[k], at[k]); most[k] = max(most[k], at[k]); } }
    }
    if least != [0, 0, 0] || most != [g.w - 1, g.h - 1, g.d - 1] { return (); }
    let z = eyes[2].to_int() - 1;
    // (The eyes go on whatever is in front there)
    while z < g.d - 1 && kept[half - 1 + g.w * (eyes[1].to_int() + g.h * (z + 1))] == 1 { z += 1; }
    while z >= 0 && kept[half - 1 + g.w * (eyes[1].to_int() + g.h * z)] == 0 { z -= 1; }
    if z < 0 { return (); }
    eyes[2] = z + 1.0;
    let seen = [kept.index_of(1)]; let been = []; for c in kept { been.push(false); } been[seen[0]] = true;
    let i = 0;
    while i < seen.len() {
        let c = seen[i]; i += 1;
        let x = c % g.w; let y = c / g.w % g.h; let z = c / g.w / g.h;
        for to in [[x - 1, y, z], [x + 1, y, z], [x, y - 1, z], [x, y + 1, z], [x, y, z - 1], [x, y, z + 1]] {
            if to[0] < 0 || to[1] < 0 || to[2] < 0 || to[0] >= g.w || to[1] >= g.h || to[2] >= g.d { continue; }
            let n = to[0] + g.w * (to[1] + g.h * to[2]);
            if kept[n] == 1 && !been[n] { been[n] = true; seen.push(n); }
        }
    }
    if seen.len() != much { return (); }
    let how = #{ wide: g.w, high: g.h, deep: g.d };
    let none = []; for c in kept { none.push(1); }
    if cube_reason(none, cube_clues(kept, how), how).contains(1) { return (); }
    let cubes = ""; for c in g.c { cubes += c; }
    let names = #{ beast: ["Somebody Furry", "A Good Boy", "The Wanderer"], bird: ["Somebody Feathery", "An Early Bird", "The Lookout"], fish: ["Somebody Wet", "The Deep One", "A Quick Swimmer"], house: ["Somebody's House", "The Corner Shop", "A Warm Kitchen"], boat: ["Somebody's Boat", "The Ferry", "A Fair Wind"], bloom: ["Somebody's Garden", "The Tall One", "A Late Bloomer"], robot: ["Somebody Clanky", "The Helper", "A New Model"], goo: ["Somebody Like You", "A Cousin", "The Round One"] };
    #{ name: plan.kind, title: pick(names[plan.kind]), w: g.w, h: g.h, d: g.d, eyes: eyes, move: move, cubes: cubes }
}

/* ---- The block ---- */

fn at_of(c) { [c % this.w, c / this.w % this.h, c / this.w / this.h] }
fn cube_of(x, y, z) { x + this.w * (y + this.h * z) }
fn long(side) { [this.w, this.h, this.d][side] }
// Whether a cube is behind the layers peeled off
fn peeled(at) { let p = this.peel; if p.n == 0 { return false; } let v = at[p.side]; if p.out > 0 { v >= this.long(p.side) - p.n } else { v < p.n } }
// The cubes that are seen
fn shown() {
    if this.peel.n == 0 { return this.cubes; }
    let all = this.cubes;
    for c in 0..all.len() { if all[c] != 0 && this.peeled(this.at_of(c)) { all[c] = 0; } }
    all
}
// The middle of what's left, from the middle of the block, and how large to show it
fn measure() {
    let least = [99, 99, 99]; let most = [-1, -1, -1];
    for c in 0..this.cubes.len() { if this.cubes[c] == 0 { continue; } let at = this.at_of(c); for k in 0..3 { least[k] = min(least[k], at[k]); most[k] = max(most[k], at[k]); } }
    this.to_mid = [(least[0] + most[0] + 1 - this.w) / 2.0, (least[1] + most[1] + 1 - this.h) / 2.0, (least[2] + most[2] + 1 - this.d) / 2.0];
    let w = most[0] - least[0] + 1; let h = most[1] - least[1] + 1; let d = most[2] - least[2] + 1;
    let across = sqrt((w * w + d * d) * 1.0); let up = h * 0.94 + across * 0.42;
    this.to_size = min(min(9.3 / across, 9.9 / up), 2.1);
}
fn look_at_it() { camera(0, 0, 20, 0, 0, 0, 28); }
// Where the block is, for drawing it and for finding what's under a finger
fn stands() {
    let turned = turn_by([this.yaw, 0, 0], 0, this.pitch, 0);
    let how = #{ x: 0.0, y: 0.0, z: 0.0, turn: turned[0], tilt: turned[1], roll: turned[2], size: this.size * this.zoom, wide: this.w, high: this.h, deep: this.d };
    let at = place_on(how, -this.mid[0], -this.mid[1], -this.mid[2]);
    let go_to = this.moves();
    // (Once it's awake it comes down onto the stand, or over it if it flies)
    let y = 0.75;
    if this.phase != "carve" { let t = limit(this.wait / 1.4, 0.0, 1.0); let low = -4.35 + this.h * how.size / 2.0 + if ["fly", "swim", "sail"].contains(statue_of(this.trek.level).move) { 1.4 } else { 0.0 }; y += (low - y) * t * t * (3.0 - 2.0 * t); }
    how.x = at[0] + go_to[0]; how.y = at[1] + y + go_to[1]; how.z = at[2];
    how
}
fn under(x, y) { this.look_at_it(); cube_at(this.shown(), this.stands(), x, y) }

// The numbers of the three rows through a cube: along X, Y, and Z
fn rows_at(at) { [at[1] + this.h * at[2], this.h * this.d + at[0] + this.w * at[2], this.h * this.d + this.w * this.d + at[0] + this.w * at[1]] }
fn row_cubes(row) {
    let all = [];
    if row < this.h * this.d { for i in 0..this.w { all.push(row * this.w + i); } return all; }
    row -= this.h * this.d;
    if row < this.w * this.d { for i in 0..this.h { all.push(this.cube_of(row % this.w, i, row / this.w)); } return all; }
    row -= this.w * this.d;
    for i in 0..this.d { all.push(this.cube_of(row % this.w, row / this.w, i)); }
    all
}
// How many cubes of a row are left, and how many of those are surely the statue's
fn counted(row) { let left = 0; let sure = 0; for c in this.row_cubes(row) { if this.cubes[c] > 0 { left += 1; } if this.cubes[c] > 1 { sure += 1; } } [left, sure] }

fn is_statue(c) { let plan = statue_of(this.trek.level); plan.cubes.sub_string(c, 1) != "." }

/* ---- Tools ---- */

// Uses a tool on a cube. A row whose number says all the rest of it goes, or all of it stays, follows by itself
fn use_tool(c, tool) {
    if this.cubes[c] == 0 { return; }
    this.help = ();
    let at = this.at_of(c);
    if tool == "pin" {
        if this.cubes[c] == 3 { sound("hard"); return; }
        let on = this.cubes[c] == 1;
        this.cubes[c] = if on { 2 } else { 1 }; sound(if on { "pin" } else { "unpin" }); this.version += 1;
        if on { for row in this.rows_at(at) { let clue = this.clues[row]; if clue < 0 { continue; } if this.counted(row)[0] == clue / 4 { this.follow(row, c, "pin"); } } }
        return;
    }
    if this.cubes[c] > 1 { sound("hard"); this.shake_at = c; this.shake_time = 0.3; this.say_so(if this.cubes[c] == 2 { "It's pinned. Use the pin to let it go." } else { "That one stays." }); return; }
    if !this.chip(c) { return; }
    for row in this.rows_at(at) { let clue = this.clues[row]; if clue < 0 { continue; } let n = this.counted(row); if n[1] == clue / 4 && n[0] > n[1] { this.follow(row, c, "hammer"); } }
}
fn follow(row, from, tool) {
    let all = this.row_cubes(row); let i = all.index_of(from);
    for k in 1..all.len() { for j in [i - k, i + k] { if j >= 0 && j < all.len() && this.cubes[all[j]] == 1 { this.falls.push([all[j], tool, k * 0.06]); } } }
}
// Chips one cube. False when it was the statue's
fn chip(c) {
    let at = this.at_of(c);
    this.look_at_it();
    let how = this.stands();
    let p = place_on(how, at[0] + 0.5 - this.w / 2.0, at[1] + 0.5 - this.h / 2.0, at[2] + 0.5 - this.d / 2.0);
    let seen = on_screen(p[0], p[1], p[2]);
    this.version += 1;
    if this.is_statue(c) {
        this.cubes[c] = 3; this.wrong += 1; this.falls = [];
        sound("crack"); shake(0.45); this.shake_at = c; this.shake_time = 0.5;
        if seen != () { burst(seen.x, seen.y, "#ff8f9c", 8); }
        this.say_so("That one's part of the statue. It holds!");
        return false;
    }
    this.cubes[c] = 0; this.measure();
    sound("chip");
    if seen != () { burst(seen.x, seen.y, "chip", 5); }
    if this.bits.len() < 24 { for i in 0..3 { this.bits.push(#{ at: p, go_to: [(random() - 0.5) * 7.0, 2.0 + random() * 4.0, 3.0 + random() * 3.0], t: 0.0, s: how.size * (0.2 + random() * 0.22), r: random() * 90.0 }); } }
    let over = true;
    for i in 0..this.cubes.len() { if this.cubes[i] != 0 && !this.is_statue(i) { over = false; break; } }
    if over { this.awake(); }
    true
}
fn awake() {
    this.phase = "alive"; this.wait = 0.0; this.falls = []; this.help = (); this.peel.n = 0; this.aim = (); this.grab = ""; this.push = [0.0, 0.0];
    this.yaw = ((this.yaw + 180.0) % 360.0 + 360.0) % 360.0 - 180.0;
    sound("alive");
    this.trek_won(this.stars_now());
}
fn stars_now() { max(3 - this.wrong - this.asked, 1) }

/* ---- Hints ---- */

fn ask() {
    if this.phase != "carve" { return; }
    sound("idea");
    this.falls = [];
    // (A pin in the wrong place would lead everything astray, so that comes first)
    for c in 0..this.cubes.len() { if this.cubes[c] == 2 && !this.is_statue(c) { this.help = #{ row: -1, side: 0, cubes: [c], keep: [], gone: [c], why: "pin" }; this.version += 1; return; } }
    let step = cube_next(this.cubes, this.clues, this.how_big());
    if step == () { return; }
    this.help = step; this.peel.n = 0; this.version += 1;
    // Turned so the row's number is seen
    if step.side == 0 { if abs(sin(this.yaw / 57.29578)) < 0.35 { this.yaw = if sin(this.yaw / 57.29578) < 0.0 { -38.0 } else { 38.0 }; } }
    else if step.side == 1 { this.pitch = if this.pitch < 0.0 { min(this.pitch, -35.0) } else { max(this.pitch, 35.0) }; }
    else if abs(cos(this.yaw / 57.29578)) < 0.35 { this.yaw = 38.0; }
}
fn help_says() {
    let step = this.help;
    if step.why == "pin" { return ["This pin is in the wrong place.", "Take it out."]; }
    let clue = this.clues[step.row]; let n = clue / 4; let groups = clue % 4;
    let gone = step.gone.len(); let keep = step.keep.len();
    let blocks = if n == 1 { "1 block" } else { counted(n, "block") };
    switch step.why {
        "none" => ["This row has a 0.", "None of it stays."],
        "done" => ["This row keeps " + blocks + ", and has " + (if n == 1 { "it." } else { "them all." }), "The rest can go."],
        "all" => ["This row keeps " + blocks + ", and that's all it has left.", "All of it stays."],
        "middle" => ["This row keeps " + blocks + " in one group.", if keep == 1 { "Wherever it starts, it covers this one." } else { "Wherever it starts, it covers these " + keep + "." }],
        "far" => ["This row keeps " + blocks + " in one group.", if gone == 1 { "It can't fit or reach this one." } else { "It can't fit or reach these " + gone + "." }],
        _ => ["This row keeps " + blocks + " in " + (if groups == 2 { "2 groups" } else { "3 groups or more" }) + ", with gaps between.", if keep > 0 && gone > 0 { "Only one way fits here." } else if keep > 0 { "Every way to do that keeps " + (if keep == 1 { "this one." } else { "these " + keep + "." }) } else { "No way to do that keeps " + (if gone == 1 { "this one." } else { "these " + gone + "." }) }]
    }
}
fn do_help() {
    let step = this.help; this.help = (); this.version += 1;
    if step.why == "pin" { for c in step.gone { this.cubes[c] = 1; } sound("unpin"); return; }
    this.asked += 1;
    let i = 0;
    for c in step.keep { this.falls.push([c, "pin", i * 0.06]); i += 1; }
    for c in step.gone { this.falls.push([c, "hammer", i * 0.06]); i += 1; }
}

/* ---- Time ---- */

fn on_frame(seconds) {
    // (A finger that went without letting go, as in a game that was saved, holds nothing)
    if this.grab != "" && fingers().len() == 0 { this.grab = ""; this.aim = (); }
    let seconds = min(seconds, 0.05);
    this.time += seconds;
    if this.talk_frame(seconds) { return true; }
    if this.trek.screen != "play" { return true; }
    let ease = 1.0 - exp(-5.0 * seconds);
    if this.phase == "carve" {
        // Rows that fall by themselves
        if this.falls.len() > 0 {
            let later = [];
            let now = this.falls; this.falls = [];
            for f in now {
                f[2] -= seconds;
                if f[2] > 0.0 { later.push(f); continue; }
                if this.phase != "carve" || this.cubes[f[0]] != 1 { continue; }
                if f[1] == "pin" { this.cubes[f[0]] = 2; this.version += 1; sound("pin"); } else if !this.chip(f[0]) { later = []; break; }
            }
            if this.phase == "carve" { this.falls = later; }
        }
        let two = fingers();
        if two.len() == 2 {
            // Two fingers bring it nearer
            let apart = distance(two[0].x, two[0].y, two[1].x, two[1].y);
            if this.pinch > 0.0 { this.zoom = limit(this.zoom * apart / this.pinch, 1.0, 2.4); }
            this.pinch = apart; this.aim = (); this.grab = "pinch"; this.push = [0.0, 0.0];
        } else { this.pinch = 0.0; }
        if this.grab == "press" { this.held += seconds; if this.held > 0.42 && this.aim != () { let c = this.aim.at; this.aim = (); this.grab = "held"; this.use_tool(c, if this.tool == "pin" { "hammer" } else { "pin" }); } }
        let x = 0.0; let y = 0.0;
        if held("a") { x -= 1.0; } if held("d") { x += 1.0; } if held("w") { y -= 1.0; } if held("s") { y += 1.0; }
        if x != 0.0 || y != 0.0 { this.turn_it(x * 110.0 * seconds, y * 80.0 * seconds); }
        else if this.grab == "" && (this.push[0] != 0.0 || this.push[1] != 0.0) {
            this.turn_it(this.push[0] * seconds, this.push[1] * seconds);
            let slow = exp(-6.0 * seconds);
            for k in 0..2 { this.push[k] *= slow; if abs(this.push[k]) < 5.0 { this.push[k] = 0.0; } }
        }
    } else {
        this.wait += seconds;
        // It turns to face whoever carved it
        this.yaw += (-22.0 - this.yaw) * ease * 0.7; this.pitch += (14.0 - this.pitch) * ease * 0.7; this.zoom += (1.0 - this.zoom) * ease;
        if this.phase == "alive" && this.wait > 4.6 { this.phase = "done"; }
    }
    // What's left moves to the middle and grows, once the hand is off it
    if this.grab == "" && this.falls.len() == 0 {
        this.size += (this.to_size - this.size) * ease * 0.5;
        for k in 0..3 { this.mid[k] += (this.to_mid[k] - this.mid[k]) * ease * 0.5; }
    }
    this.shake_time = max(this.shake_time - seconds, 0.0);
    let bits = []; for b in this.bits { b.t += seconds; if b.t < 0.8 { bits.push(b); } } this.bits = bits;
    this.note_frame(seconds);
    true
}
fn turn_it(x, y) { this.yaw += x; this.pitch = limit(this.pitch + y, -85.0, 85.0); }

/* ---- Fingers and keys ---- */

fn strip_y() { view_height() - 0.235 }
fn deepest() { this.long(this.peel.side) - 1 }
fn peel_to(n) {
    // (The side that's peeled is the one that's seen best when it begins)
    if this.peel.n == 0 {
        let r = 57.29578;
        let sides = [[0, sin(this.yaw / r) * -cos(this.pitch / r)], [1, sin(this.pitch / r)], [2, cos(this.yaw / r) * cos(this.pitch / r)]];
        let best = sides[2]; for s in sides { if abs(s[1]) > abs(best[1]) + 0.05 { best = s; } }
        this.peel.side = best[0]; this.peel.out = if best[1] < 0.0 { -1 } else { 1 };
    }
    n = limit(n, 0, this.deepest());
    if n != this.peel.n { this.peel.n = n; this.version += 1; this.cursor = (); sound("peel"); }
}
fn strip_to(x) { this.peel_to((limit((x - 0.2) / 0.6, 0.0, 1.0) * this.deepest()).round().to_int()); }

fn on_press(x, y) {
    if this.talking() || this.trek.screen != "play" { return false; }
    if this.phase == "alive" { if this.wait > 1.2 { this.phase = "done"; return "keep"; } return false; }
    if this.phase != "carve" { return false; }
    this.keys = false;
    if this.help != () { this.help = (); this.version += 1; }
    this.push = [0.0, 0.0]; this.last = [x, y]; this.down = [x, y]; this.held = 0.0;
    if y > this.strip_y() - 0.05 { this.grab = if y < this.strip_y() + 0.075 { "peel" } else { "none" }; if this.grab == "peel" { this.strip_to(x); } return "keep"; }
    this.grab = "press";
    this.aim = this.under(x, y);
    "keep"
}
fn on_move(x, y) {
    if this.grab == "" || this.phase != "carve" { return false; }
    let dx = x - this.last[0]; let dy = y - this.last[1];
    this.last = [x, y];
    if this.grab == "peel" { this.strip_to(x); return "keep"; }
    // (Off the block it was pressed on, or a little way along, it's a turn and never a chip)
    if this.grab == "press" && distance(x, y, this.down[0], this.down[1]) > 0.022 { this.grab = "turn"; this.aim = (); dx = x - this.down[0]; dy = y - this.down[1]; }
    if this.grab == "turn" && fingers().len() < 2 {
        let by = [dx * 230.0, dy * 200.0];
        this.turn_it(by[0], by[1]);
        for k in 0..2 { this.push[k] = limit(this.push[k] * 0.6 + by[k] * 14.0, -260.0, 260.0); }
        this.taught = max(this.taught, 1);
    }
    "keep"
}
fn on_release(x, y) {
    if this.grab == "" { return false; }
    let was = this.grab; this.grab = "";
    if was == "press" && this.aim != () { let c = this.aim.at; this.aim = (); this.taught = 2; this.use_tool(c, this.tool); }
    this.aim = ();
    if abs(this.push[0]) + abs(this.push[1]) < 60.0 { this.push = [0.0, 0.0]; }
    "keep"
}

// The seen side nearest to the one chosen, the way an arrow points. Past the last one, the stone turns
fn step_to(dx, dy) {
    this.look_at_it();
    let how = this.stands(); let all = this.shown();
    let from = this.cursor;
    let at = if from == () { #{ x: 0.5, y: 0.62 } } else { this.side_seen(how, from) };
    if at == () { at = #{ x: 0.5, y: 0.62 }; }
    let best = (); let far = 99.0;
    for c in 0..all.len() {
        if all[c] == 0 { continue; }
        let p = this.at_of(c);
        for side in 0..3 { for out in [-1, 1] {
            let to = p[side] + out;
            if to >= 0 && to < this.long(side) { let q = p; q[side] = to; if all[this.cube_of(q[0], q[1], q[2])] != 0 { continue; } }
            let one = #{ at: c, side: side, out: out };
            if from != () && from.at == c && from.side == side && from.out == out { continue; }
            let seen = this.side_seen(how, one);
            if seen == () { continue; }
            let x = seen.x - at.x; let y = seen.y - at.y;
            let along = x * dx + y * dy; let aside = abs(x * dy) + abs(y * dx);
            if from != () && (along < 0.004 || aside > along * 1.3) { continue; }
            let score = if from == () { abs(x) + abs(y) } else { along + aside * 2.0 };
            if score >= far { continue; }
            let hit = cube_at(all, how, seen.x, seen.y);
            if hit == () || hit.at != c || hit.side != side { continue; }
            far = score; best = one;
        } }
    }
    if best == () { this.turn_it(-dx * 24.0, -dy * 20.0); } else { this.cursor = best; }
}
fn side_seen(how, one) {
    let p = this.at_of(one.at);
    let q = [p[0] + 0.5 - this.w / 2.0, p[1] + 0.5 - this.h / 2.0, p[2] + 0.5 - this.d / 2.0];
    q[one.side] += one.out * 0.5;
    let at = place_on(how, q[0], q[1], q[2]);
    on_screen(at[0], at[1], at[2])
}

fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.talking() { return false; }
    if this.on_map() { return false; }
    if key == "m" || key == "Escape" { return this.on_spot("map"); }
    if this.phase == "alive" { this.phase = "done"; return "keep"; }
    if this.phase == "done" { if key == " " { return this.on_spot("on"); } if key == "r" { return this.on_spot("again"); } return false; }
    if key == "h" { return this.on_spot("hint"); }
    if this.help != () { if key == " " || key == "Enter" { return this.on_spot("do"); } this.help = (); this.version += 1; }
    switch key {
        "ArrowLeft" => { this.keys = true; this.step_to(-1.0, 0.0); return "keep"; }
        "ArrowRight" => { this.keys = true; this.step_to(1.0, 0.0); return "keep"; }
        "ArrowUp" => { this.keys = true; this.step_to(0.0, -1.0); return "keep"; }
        "ArrowDown" => { this.keys = true; this.step_to(0.0, 1.0); return "keep"; }
        " " | "Enter" => {
            this.keys = true;
            if this.cursor == () || this.shown()[this.cursor.at] == 0 { this.cursor = (); this.step_to(0.0, 0.0); return "keep"; }
            let was = this.cursor;
            this.use_tool(was.at, this.tool);
            // On to what was behind it
            if this.phase == "carve" && this.cubes[was.at] == 0 { this.cursor = (); this.look_at_it(); let s = this.side_seen(this.stands(), was); if s != () { let c = this.under(s.x, s.y); if c != () { this.cursor = #{ at: c.at, side: c.side, out: c.out }; } } }
            return "keep";
        }
        "x" => return this.on_spot(if this.tool == "pin" { "hammer" } else { "pin" }),
        "q" => { this.peel_to(this.peel.n - 1); return "keep"; }
        "e" => { this.peel_to(this.peel.n + 1); return "keep"; }
        "w" | "a" | "s" | "d" => return "keep",
        _ => {}
    }
    false
}

fn spots() {
    if this.talking() { return talk_spots(); }
    let h = view_height();
    if this.on_map() { return this.trek_spots(); }
    if this.phase == "done" { return this.trek_end_spots(); }
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "Map" }];
    if this.phase != "carve" { return all; }
    all.push(#{ id: "hint", x: 0.85, y: 0.03, w: 0.12, h: 0.12, label: "A hint" });
    if this.help != () { all.push(#{ id: "do", x: 0.5, y: h - 0.15, w: 0.45, h: 0.12, label: "Do it for me" }); all.push(#{ id: "ok", x: 0.05, y: h - 0.15, w: 0.4, h: 0.12, label: "Got it" }); return all; }
    all.push(#{ id: "hammer", x: 0.2, y: h - 0.145, w: 0.29, h: 0.125, label: "Hammer, to chip blocks away" });
    all.push(#{ id: "pin", x: 0.51, y: h - 0.145, w: 0.29, h: 0.125, label: "Pin, to keep blocks" });
    all
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.on_map() || this.phase == "done" || id == "map" { return this.trek_spot(id); }
    sound("tap");
    switch id {
        "hint" => { if this.help != () { this.help = (); this.version += 1; } else { this.ask(); } return "keep"; }
        "do" => { this.do_help(); return "keep"; }
        "ok" => { this.help = (); this.version += 1; return "keep"; }
        "hammer" | "pin" => { this.tool = id; return "keep"; }
        _ => {}
    }
    false
}

fn status() { "" }
fn finished() { false }
fn share() { if this.trek.reached < 2 { return ""; } "I woke " + counted((this.trek.reached - 1), "statue") + " and won " + counted(this.trek_total(), "star") + "." }

/* ---- The demo ---- */

fn watch_start() { this.trek_away(); }
// Where a cube is seen, or ()
fn seen_cube(c) {
    this.look_at_it();
    let how = this.stands(); let all = this.shown();
    if all[c] == 0 { return (); }
    for side in 0..3 { for out in [-1, 1] {
        let at = this.side_seen(how, #{ at: c, side: side, out: out });
        if at == () || at.y > this.strip_y() - 0.06 { continue; }
        let hit = cube_at(all, how, at.x, at.y);
        if hit != () && hit.at == c { return [at.x, at.y]; }
    } }
    ()
}
// The layers are drawn off with the slider under the block
fn peel_press(n) { let y = this.strip_y(); let now = this.peel.n; let far = this.deepest(); #{ act: ["pull", 0.2 + 0.6 * now / far, y, 0.2 + 0.6 * n / far, y], aim: 0.4, rest: 0.4 } }
fn next_press() {
    if this.phase == "done" { if this.end_seen != true { this.end_seen = true; return ["wait", 2.5]; } return #{ act: ["spot", "on"], aim: 0.6, rest: 1.0 }; }
    this.end_seen = false;
    if this.phase != "carve" || this.falls.len() > 0 { return (); }
    if this.seen_level != this.trek.level { this.seen_level = this.trek.level; this.todo = []; this.turned = 0; this.steps = 0; return ["wait", 1.0]; }
    // It holds still before anything is hit
    if abs(this.push[0]) + abs(this.push[1]) > 1.0 || abs(this.size - this.to_size) > 0.08 { return (); }
    for k in 0..3 { if abs(this.mid[k] - this.to_mid[k]) > 0.12 { return (); } }
    let cubes = this.cubes;
    this.todo = this.todo.filter(|t| cubes[t[0]] == 1);
    if this.todo.len() == 0 {
        // A row is looked at first, with why some of it goes or stays
        if this.peel.n > 0 { return this.peel_press(0); }
        let asked = this.asked; this.ask(); this.asked = asked;
        if this.help == () { return "next"; }
        for c in this.help.gone { this.todo.push([c, "hammer"]); } for c in this.help.keep { this.todo.push([c, "pin"]); }
        this.turned = 0; this.steps += 1;
        return ["wait", if this.steps < 4 { 3.0 } else { 1.1 }];
    }
    if this.help != () { this.help = (); this.version += 1; }
    for t in this.todo {
        let at = this.seen_cube(t[0]);
        if at == () { continue; }
        this.turned = 0;
        if this.tool != t[1] { return #{ act: ["spot", t[1]], aim: 0.4, rest: 0.2 }; }
        return #{ act: ["press", at[0], at[1]], aim: 0.32, rest: 0.18 };
    }
    // Hidden behind others: the block turns, then layers come off, and then it's reached by itself
    this.turned += 1;
    if this.turned == 1 { return #{ act: ["pull", 0.7, 0.8, 0.35, 0.72], aim: 0.3, rest: 0.5 }; }
    if this.turned < 2 + this.long(this.peel.side) && this.peel.n < this.deepest() {
        let was = this.peel; let c = this.todo[0][0];
        for n in was.n + 1..this.deepest() + 1 { this.peel_to(n); let at = this.seen_cube(c); if at != () { this.peel.n = was.n; return this.peel_press(n); } }
        this.peel = was; this.version += 1;
    }
    for t in this.todo { this.falls.push([t[0], t[1], 0.0]); }
    ["wait", 0.4]
}

/* ---- Drawing ---- */

fn color_of(letter) { #{ r: "#ff6b5e", g: "#5fca62", b: "#4aa8f5", y: "#ffd046", o: "#ff9a3d", p: "#ff9ac4", v: "#a57cf5", w: "#fbf7ff", k: "#4a4470", n: "#a8707e", t: "#3fc9bb", s: "#ffd9c4", G: "#2f9e6a" }[letter] ?? "#ffffff" }

// How the statue moves once it's awake: to the right, up, a turn, and a roll
fn moves() {
    if this.phase == "carve" || this.wait < 1.6 { return [0.0, 0.0, 0.0, 0.0]; }
    let t = this.wait - 1.6; let soft = min(t, 1.0);
    let plan = statue_of(this.trek.level);
    let at = switch plan.move {
        "hop" => [0.0, abs(sin(t * 5.0)) * 0.7, 0.0, sin(t * 5.0) * 4.0],
        "run" => [sin(t * 1.6) * 0.5, abs(sin(t * 9.0)) * 0.15, sin(t * 1.6) * 10.0, sin(t * 9.0) * 2.5],
        "fly" => [sin(t * 1.3) * 0.6, 0.5 + sin(t * 2.2) * 0.5, 0.0, sin(t * 1.3) * 12.0],
        "swim" => [sin(t * 1.5) * 0.4, sin(t * 2.6) * 0.3, sin(t * 3.4) * 14.0, 0.0],
        "sail" => [0.0, sin(t * 2.4) * 0.2, 0.0, sin(t * 2.0) * 8.0],
        "dance" => [sin(t * 3.0) * 0.4, abs(sin(t * 6.0)) * 0.3, sin(t * 3.0) * 24.0, sin(t * 3.0) * 6.0],
        "wag" => [0.0, abs(sin(t * 3.0)) * 0.1, sin(t * 7.0) * 7.0, 0.0],
        "rock" => [0.0, 0.0, 28.0, sin(t * 3.0) * 13.0],
        _ => [0.0, 0.0, sin(t * 1.4) * 10.0, sin(t * 2.2) * 5.0]
    };
    for k in 0..4 { at[k] *= soft; }
    at
}

// A block of stone with its numbers. A pinned one is rounder with a gem in each side, so it isn't told by color alone
fn draw_cube(c, all, look, step) {
    let v = all[c];
    let at = this.at_of(c);
    let sides = [false, false, false]; let any = false;
    for side in 0..3 { for out in [-1, 1] {
        let to = at[side] + out;
        if to >= 0 && to < this.long(side) { let q = at; q[side] = to; if all[this.cube_of(q[0], q[1], q[2])] != 0 { continue; } }
        sides[side] = true; any = true;
    } }
    if !any { return; }
    let rows = this.rows_at(at); let numbers = [(), (), ()]; let groups = [1, 1, 1]; let faint = [false, false, false];
    for side in 0..3 {
        if !sides[side] || (step != () && step.side != side) { continue; }
        let clue = this.clues[rows[side]];
        if clue < 0 { continue; }
        numbers[side] = clue / 4; groups[side] = max(clue % 4, 1);
        let n = this.counted(rows[side]); faint[side] = n[0] == n[1] && step == ();
    }
    let color = if v == 2 { "#46cfc0" } else if v == 3 { "#ffa3ad" } else if (at[0] + at[1] + at[2]) % 2 == 0 { look.stone } else { look.stone2 };
    if step != () { color = if step.gone.contains(c) { "#ff9d5c" } else if step.keep.contains(c) { "#46cfc0" } else if v == 1 { "#ffe9a8" } else { color }; }
    let how = #{ x: at[0] + 0.5 - this.w / 2.0, y: at[1] + 0.5 - this.h / 2.0, z: at[2] + 0.5 - this.d / 2.0, w: 0.97, h: 0.97, d: 0.97, round: if v == 2 { 0.24 } else { 0.075 }, color: color, numbers: numbers, groups: groups, faint: faint, cracked: v == 3 };
    solid_block(how);
}

fn draw() {
    if this.on_map() { this.draw_map(); this.draw_talk(); return; }
    let land = land_of(this.trek.level);
    let look = content("halls")[land];
    this.look_at_it();
    draw_place(land, look);
    let how = this.stands();
    if this.phase == "carve" {
        let all = this.shown(); let step = this.help;
        if step != () {
            // Only the row the hint is about is solid, and the rest is a ghost
            if model("row", this.version) { for c in step.cubes { if all[c] != 0 { this.draw_cube(c, this.only(step.cubes), look, step); } } end_model(); }
            if model("ghost", this.version) { for c in 0..all.len() { if all[c] == 0 || step.cubes.contains(c) { continue; } let at = this.at_of(c); solid_block(#{ x: at[0] + 0.5 - this.w / 2.0, y: at[1] + 0.5 - this.h / 2.0, z: at[2] + 0.5 - this.d / 2.0, w: 0.9, h: 0.9, d: 0.9, round: 0.06, color: fade(look.stone, 0.07) }); } end_model(); }
            solid_model("row", how); solid_model("ghost", how);
        } else {
            if model("stone", this.version) { for c in 0..all.len() { if all[c] != 0 { this.draw_cube(c, all, look, ()); } } end_model(); }
            let shown = how;
            if this.shake_time > 0.0 { shown.x += sin(this.shake_time * 60.0) * this.shake_time * 0.25; }
            solid_model("stone", shown);
        }
        // What a press would hit, before the finger lifts
        let on = if this.aim != () { this.aim } else if this.keys && this.cursor != () && all[this.cursor.at] != 0 { this.cursor } else { () };
        if on != () && step == () { this.draw_aim(how, on); }
    } else { this.draw_statue(how); }
    for b in this.bits { let t = b.t; solid_block(#{ x: b.at[0] + b.go_to[0] * t, y: b.at[1] + b.go_to[1] * t - 9.0 * t * t, z: b.at[2] + b.go_to[2] * t, w: b.s, h: b.s * 0.8, d: b.s * 0.9, round: b.s * 0.1, turn: b.r + t * 400.0, tilt: b.r * 2.0 + t * 300.0, color: look.stone }); }
    this.draw_words(look, land, how);
    this.draw_note(0.24);
    this.draw_talk();
}
fn only(list) { let all = []; for c in 0..this.cubes.len() { all.push(0); } for c in list { all[c] = this.cubes[c]; } all }
// A frame around the side that would be hit
fn draw_aim(how, on) {
    let p = this.at_of(on.at);
    let mid = [p[0] + 0.5 - this.w / 2.0, p[1] + 0.5 - this.h / 2.0, p[2] + 0.5 - this.d / 2.0];
    mid[on.side] += on.out * 0.5;
    let a = (on.side + 1) % 3; let b = (on.side + 2) % 3;
    let corners = [];
    for k in [[-1, -1], [1, -1], [1, 1], [-1, 1], [-1, -1]] { let q = mid; q[a] += k[0] * 0.46; q[b] += k[1] * 0.46; let at = place_on(how, q[0], q[1], q[2]); let s = on_screen(at[0], at[1], at[2]); if s == () { return; } corners.push([s.x, s.y]); }
    tube(corners, 0.013, if this.tool == "pin" { "#18a89a" } else { "#ff8a2b" });
}

fn draw_statue(how) {
    let plan = statue_of(this.trek.level);
    let go_to = this.moves();
    let turned = turn_by([this.yaw + go_to[2], 0, 0], 0, this.pitch, go_to[3]);
    how.turn = turned[0]; how.tilt = turned[1]; how.roll = turned[2];
    // Color runs up through it, a layer at a time
    let look = content("halls")[land_of(this.trek.level)];
    for y in 0..this.h {
        let on = this.wait - 0.3 - y * 1.1 / this.h > 0.0;
        if model("layer" + y + on, this.trek.level * 100 + 7) {
            for x in 0..this.w { for z in 0..this.d {
                let c = this.cube_of(x, y, z); let letter = plan.cubes.sub_string(c, 1);
                if letter == "." { continue; }
                solid_block(#{ x: x + 0.5 - this.w / 2.0, y: y + 0.5 - this.h / 2.0, z: z + 0.5 - this.d / 2.0, w: 1.0, h: 1.0, d: 1.0, round: if on { 0.17 } else { 0.08 }, color: if on { color_of(letter) } else { look.stone }, look: if on && letter != "w" { "jelly" } else { "plain" } });
            } }
            end_model();
        }
        solid_model("layer" + y + on, how);
    }
    let t = this.wait - 1.5;
    if t < 0.0 { return; }
    let blink = t % 2.6 > 2.45 || t < 0.12;
    if model("eyes" + blink, this.trek.level * 100 + 7) {
        let e = plan.eyes; let s = e[3];
        for k in [-1, 1] {
            let x = e[0] - this.w / 2.0 + k * e[4]; let y = e[1] - this.h / 2.0; let z = e[2] - this.d / 2.0;
            if blink { solid_block(#{ x: x, y: y, z: z + 0.03, w: s * 0.72, h: s * 0.13, d: 0.12, round: 0.05, color: "#2b2340" }); continue; }
            solid_ball(#{ x: x, y: y, z: z, w: s * 0.92, h: s, d: s * 0.36, color: "#ffffff" });
            solid_ball(#{ x: x - k * s * 0.06, y: y - s * 0.03, z: z + s * 0.13, w: s * 0.5, h: s * 0.58, d: s * 0.2, color: "#2b2340" });
            solid_ball(#{ x: x - k * s * 0.06 + s * 0.1, y: y + s * 0.13, z: z + s * 0.215, w: s * 0.17, h: s * 0.19, d: s * 0.08, color: "#ffffff", look: "glow" });
        }
        end_model();
    }
    solid_model("eyes" + blink, how);
}

fn draw_place(land, look) {
    sky(look.top, look.low);
    sunlight(-0.4, 0.75, 0.75, 1.0);
    if model("place" + land) {
        let y = -5.6;
        solid_block(#{ x: 0, y: y - 0.5, z: -8, w: 60, h: 1, d: 40, color: look.floor, look: look.look });
        // The stand it was carved on
        solid_can(#{ x: 0, y: y + 0.35, z: 0, w: 7.4, h: 0.8, round: 0.2, color: "#f3eefb" }); solid_can(#{ x: 0, y: y + 0.85, z: 0, w: 6.2, h: 0.4, round: 0.15, color: look.stone2 });
        switch land {
            0 => { for i in 0..9 { let x = (i - 4) * 2.6 + luck(i) * 1.2; solid_ball(#{ x: x, y: y + 0.7, z: -9.0 - luck(i + 5) * 4.0, w: 3.4, h: 2.6 + luck(i + 9) * 2.0, d: 3, color: if i % 2 == 0 { "#58b86a" } else { "#6ccc78" }, look: "grass" }); } for i in 0..8 { let x = (i - 3.5) * 1.5; solid_can(#{ x: x, y: y + 0.4, z: -3.0 - luck(i) * 2.0, w: 0.1, h: 0.9, color: "#3f9a55" }); solid_ball(#{ x: x, y: y + 0.95, z: -3.0 - luck(i) * 2.0, size: 0.5, color: ["#ff9ac4", "#ffd046", "#ffffff"][i % 3] }); } }
            1 => { for i in 0..4 { let x = [-7.0, -4.6, 5.2, 7.4][i]; solid_can(#{ x: x, y: y + 0.8, z: -6, w: 0.6, h: 3.2, round: 0.1, color: "#8a6fb0", look: "wood" }); solid_can(#{ x: x, y: y + 2.4, z: -6, w: 0.75, h: 0.25, round: 0.08, color: "#ffffff" }); } solid_can(#{ x: 8, y: y + 3.6, z: -16, w: 2.4, h: 8, top: 0.7, color: "#ffffff" }); solid_can(#{ x: 8, y: y + 3.6, z: -16, w: 2.3, h: 2, top: 0.95, color: "#ff6b5e" }); solid_can(#{ x: 8, y: y + 8.3, z: -16, w: 2, h: 1.6, top: 0, color: "#ff6b5e" }); }
            2 => { solid_ball(#{ x: -5.6, y: y + 1.3, z: -6, size: 2.6, color: "#ff6b5e" }); solid_can(#{ x: -5.6, y: y + 1.3, z: -6, w: 2.64, h: 0.5, round: 0.1, color: "#ffffff" }); for i in 0..3 { solid_block(#{ x: 5.4 + (i % 2) * 0.3, y: y + 0.8 + i * 1.6, z: -6, w: 1.6, h: 1.6, d: 1.6, turn: i * 17, round: 0.12, color: ["#4aa8f5", "#ffd046", "#5fca62"][i] }); } solid_block(#{ x: 0, y: y + 4.6, z: -13, w: 40, h: 0.5, d: 2, color: "#cbb8f0" }); for i in 0..9 { solid_block(#{ x: (i - 4) * 1.7, y: y + 5.9, z: -13, w: 1.3, h: 1.7 + luck(i) * 1.0, d: 1.2, round: 0.1, color: ["#ff9ac4", "#4aa8f5", "#ffd046", "#3fc9bb"][i % 4] }); } }
            _ => { for i in 0..4 { let x = [-8.4, -5.4, 5.4, 8.4][i]; let z = if i == 0 || i == 3 { -10 } else { -6 }; solid_can(#{ x: x, y: y + 6, z: z, w: 1.3, h: 13, color: "#efdcea", look: "stone" }); solid_block(#{ x: x, y: y + 0.35, z: z, w: 1.9, h: 0.7, d: 1.9, round: 0.1, color: "#d8bfd6" }); } // A tall window with a round top, set in a stone frame
                solid_can(#{ x: 0, y: y + 9.5, z: -16.3, w: 8.4, h: 0.4, d: 8.4, tilt: 90, color: "#d8bfd6" }); solid_block(#{ x: 0, y: y + 5, z: -16.3, w: 8.4, h: 9, d: 0.4, color: "#d8bfd6" }); solid_block(#{ x: 0, y: y + 0.4, z: -15.9, w: 9.4, h: 0.6, d: 1.0, round: 0.1, color: "#efdcea" }); solid_can(#{ x: 0, y: y + 9.5, z: -16, w: 7, h: 0.3, tilt: 90, color: "#ffe6b0", look: "glow" }); for a in [-50.0, 0.0, 50.0] { put_rod(sin(a.to_radians()) * 1.75, y + 9.5 + cos(a.to_radians()) * 1.75, -15.8, 0.22, 3.5, "#8f78b8", 0, -a); }
                solid_block(#{ x: 0, y: y + 5, z: -16, w: 7, h: 9, d: 0.3, color: "#ffe6b0", look: "glow" }); for x in [-1.8, 0, 1.8] { solid_block(#{ x: x, y: y + 5, z: -15.8, w: 0.25, h: 9, d: 0.3, color: "#8f78b8" }); } for up in [3.4, 6.4, 9.4] { solid_block(#{ x: 0, y: y + up, z: -15.8, w: 7, h: 0.25, d: 0.3, color: "#8f78b8" }); } }
        }
        end_model();
    }
    solid_model("place" + land, #{ x: 0 });
}

fn draw_words(look, land, how) {
    let h = view_height();
    if this.phase == "done" { let plan = statue_of(this.trek.level); this.draw_trek_end(#{ title: plan.title, good: true, stars: this.stars_now(), goo: "#5fd9c4", mood: "joy" }); return; }
    let name = if this.phase == "alive" { statue_of(this.trek.level).title } else { this.trek_name() };
    rect(0.26, 0.045, 0.48, 0.09, 0.045, paint("shade"));
    text(name, if this.phase == "alive" { 0.5 } else { 0.4 }, 0.092, fits(name, if this.phase == "alive" { 0.42 } else { 0.24 }, 0.048), paint("light"));
    if this.phase == "carve" { for i in 0..3 { sign("star", 0.535 + i * 0.058, 0.065, 0.05, 0.05, if i < this.stars_now() { paint("star") } else { "#ffffff30" }); } }
    for b in this.spots() {
        switch b.id {
            "map" => draw_map_button(b),
            "hint" => { rect(b.x, b.y, b.w, b.h, 0.04, paint("button")); let x = b.x + 0.06; let y = b.y + 0.055; oval(x - 0.03, y - 0.035, 0.06, 0.06, "#fffbe8"); rect(x - 0.014, y + 0.019, 0.028, 0.022, 0.005, "#fffbe8"); }
            "hammer" | "pin" => {
                let on = this.tool == b.id;
                rect(b.x, b.y, b.w, b.h, 0.045, if on { if b.id == "pin" { "#23b5a6" } else { paint("button") } } else { paint("shade") });
                if on { ring(b.x + 0.006, b.y + 0.006, b.w - 0.012, b.h - 0.012, 0.007, "#ffffffd0"); }
                let x = b.x + 0.065; let y = b.y + b.h / 2.0;
                if b.id == "hammer" { tube([[x - 0.022, y + 0.032], [x + 0.012, y - 0.012]], 0.013, "#7a4a6a"); tube([[x - 0.012, y - 0.03], [x + 0.032, y + 0.004]], 0.026, "#e6e9ff"); }
                else { tube([[x, y - 0.005], [x, y + 0.038]], 0.008, "#e6e9ff"); oval(x - 0.022, y - 0.038, 0.044, 0.04, if on { "#ffffff" } else { "#46cfc0" }); }
                text(if b.id == "pin" { "Keep" } else { "Chip" }, b.x + 0.185, y + 0.002, 0.05, if on && b.id == "hammer" { paint("button_ink") } else { paint("light") });
            }
            "do" => draw_button(b, "Do It for Me"),
            "ok" => draw_button(b, "Got It", paint("good"), true),
            _ => {}
        }
    }
    if this.phase != "carve" { return; }
    if this.help != () {
        let says = this.help_says();
        rect(0.05, h - 0.35, 0.9, 0.175, 0.05, "#fff6e6");
        text(says[0], 0.5, h - 0.297, fits(says[0], 0.84, 0.046), "#2b2340"); text(says[1], 0.5, h - 0.228, fits(says[1], 0.84, 0.046), "#2f8a5c");
        // Orange with a cross goes, teal with a check stays
        for c in this.help.cubes {
            let gone = this.help.gone.contains(c);
            if !gone && !this.help.keep.contains(c) { continue; }
            let p = this.at_of(c); let at = place_on(how, p[0] + 0.5 - this.w / 2.0, p[1] + 0.5 - this.h / 2.0, p[2] + 0.5 - this.d / 2.0); let s = on_screen(at[0], at[1], at[2]);
            if s != () { let r = 0.034; plain_oval(s.x - r / 1.4, s.y - r / 1.4, r * 1.43, r * 1.43, "#ffffffe8"); plain_sign(if gone { "cross" } else { "check" }, s.x - r / 2.0, s.y - r / 2.0, r, r, if gone { "#d9480f" } else { "#0f8a7c" }); }
        }
        return;
    }
    // The slider that peels it
    let y = this.strip_y();
    let n = this.deepest(); let x = 0.2 + 0.6 * this.peel.n / max(n, 1);
    rect(0.17, y - 0.004, 0.66, 0.032, 0.016, paint("shade"));
    for i in 0..n + 1 { plain_oval(0.2 + 0.6 * i / max(n, 1) - 0.006, y + 0.006, 0.012, 0.012, "#ffffff90"); }
    for i in 0..3 { rect(0.055 + i * 0.02, y - 0.02 + i * 0.004, 0.012, 0.06 - i * 0.008, 0.004, fade("#ffffff", 0.95 - i * 0.28)); }
    rect(x - 0.034, y - 0.028, 0.068, 0.078, 0.028, paint("button")); for i in [-1, 0, 1] { plain_rect(x + i * 0.012 - 0.002, y - 0.006, 0.004, 0.034, "#7a4a1a"); }
    if this.taught < 2 && !this.talking() { hint(if this.taught == 0 { "Slide to turn it" } else { "Tap a block with a 0 to chip it" }, h - 0.34); }
}

fn draw_map() {
    this.look_at_it();
    draw_place(this.trek.page, content("halls")[this.trek.page]);
    this.draw_trek();
}
