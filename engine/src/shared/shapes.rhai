/* ---- Solid things in one line, for scenery and buildings made of many ---- */
// Each is at x, y, z and w wide, h high, and d deep. put_ ones have y at their middle, as the engine's own do, and stand_
// ones stand on it. Use solid_block and the others for anything these leave out.

fn put_box(x, y, z, w, h, d, color) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color }); }
fn put_box(x, y, z, w, h, d, color, round) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color, round: round }); }
fn put_wood(x, y, z, w, h, d, color) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, round: 0.03, color: color, look: "wood" }); }
fn put_rock(x, y, z, w, h, d, color, turn) { solid_block(#{ x: x, y: y, z: z, w: w, h: h, d: d, turn: turn, round: 0.18, color: color, look: "rock" }); }
// `top` is how wide its top is beside its foot: 0 for a point
fn put_can(x, y, z, w, h, color) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, color: color }); }
fn put_can(x, y, z, w, h, color, top) { solid_can(#{ x: x, y: y, z: z, w: w, h: h, color: color, top: top }); }
fn put_ball(x, y, z, size, color) { solid_ball(#{ x: x, y: y, z: z, size: size, color: color }); }
fn put_egg(x, y, z, w, h, color) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w, color: color }); }
fn put_egg(x, y, z, w, h, d, color) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: d, color: color }); }
fn put_lamp(x, y, z, size, color) { solid_ball(#{ x: x, y: y, z: z, size: size, color: color, look: "glow" }); }
fn put_bush(x, y, z, w, h, color) { solid_ball(#{ x: x, y: y, z: z, w: w, h: h, d: w, color: color, look: "grass" }); }
// A round stick, leaning by tilt and roll in degrees
fn put_rod(x, y, z, w, long, color, tilt, roll) { solid_can(#{ x: x, y: y, z: z, w: w, h: long, round: w * 0.3, color: color, tilt: tilt, roll: roll }); }

// (Their edges are rounded by how small they are, so furniture and small things never look sharp)
fn stand_box(x, y, z, w, h, d, color) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.16, color: color }); }
fn stand_box(x, y, z, w, h, d, color, look) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.1, color: color, look: look }); }
fn stand_box(x, y, z, w, h, d, color, look, turn, tilt, roll) { solid_block(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, round: min(min(w, h), d) * 0.14, color: color, look: look, turn: turn, tilt: tilt, roll: roll }); }
fn stand_egg(x, y, z, w, h, d, color) { solid_ball(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, color: color }); }
fn stand_egg(x, y, z, w, h, d, color, look) { solid_ball(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, d: d, color: color, look: look }); }
fn stand_can(x, y, z, w, h, top, color) { solid_can(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, top: top, round: min(w, h) * 0.08, color: color }); }
fn stand_can(x, y, z, w, h, top, color, look) { solid_can(#{ x: x, y: y + h / 2.0, z: z, w: w, h: h, top: top, round: min(w, h) * 0.06, color: color, look: look }); }

/* ---- Things that grow, beside the engine's own solid_tree ---- */
// Each stands at x, y, z, and `seed` makes one a little different from the next.

// A round cap with dots, `size` wide
fn grow_toadstool(x, y, z, size, color) {
    solid_can(#{ x: x, y: y + 0.27 * size, z: z, w: 0.25 * size, h: 0.6 * size, color: "#fff3e0" });
    solid_ball(#{ x: x, y: y + 0.65 * size, z: z, w: size, h: 0.61 * size, color: color });
    for i in 0..4 { let a = i * 1.6; solid_ball(#{ x: x + sin(a) * 0.31 * size, y: y + 0.85 * size, z: z + cos(a) * 0.31 * size, size: 0.15 * size, color: "#ffffff" }); }
}
// `high` to its flower, and as thick as `size` says
fn grow_cactus(x, y, z, size, high, color, seed) {
    solid_can(#{ x: x, y: y + high / 2.0, z: z, w: 0.46 * size, h: high, round: 0.2 * size, color: color });
    for s in [-1, 1] {
        let up = y + high * (0.45 + luck(seed + s) * 0.25);
        solid_ball(#{ x: x + s * 0.36 * size, y: up, z: z, w: 0.5 * size, h: 0.26 * size, color: color });
        solid_can(#{ x: x + s * 0.5 * size, y: up + 0.26 * size, z: z, w: 0.28 * size, h: 0.56 * size, round: 0.12 * size, color: color });
    }
    solid_ball(#{ x: x, y: y + high + 0.02, z: z, size: 0.34 * size, color: "#ff7fa8" });
}
// Its top is `lean` to the right of its foot
fn grow_palm(x, y, z, size, high, lean) {
    solid_stalk(#{ x: x, y: y, z: z, w: 0.34 * size, h: high, top: 0.6, lean_x: lean, color: "#b98a5a" });
    for i in 0..7 { let a = i * 0.8976; solid_ball(#{ x: x + lean + sin(a) * 0.75 * size, y: y + high - 0.12 * size, z: z + cos(a) * 0.75 * size, w: 0.42 * size, h: 0.13 * size, d: 1.7 * size, turn: a * 57.2958, tilt: 24, color: ["#3fae6a", "#5fc870"][i % 2] }); }
    solid_ball(#{ x: x + lean + 0.16 * size, y: y + high - 0.24 * size, z: z + 0.16 * size, size: 0.32 * size, color: "#8a5a3c" });
}
// Three points of ice or crystal, the tallest `size` high. `look` is such as "jelly" for ice and "glow" for light
fn grow_crystals(x, y, z, size, color, look) {
    for i in 0..3 { let up = i % 2; solid_can(#{ x: x + (i - 1) * 0.175 * size, y: y + (0.27 + up * 0.16) * size, z: z + up * 0.08 * size, w: 0.225 * size, h: (0.67 + up * 0.33) * size, top: 0.1, sides: 6, roll: (i - 1) * 16.0, color: color, look: look }); }
}
// A tall mushroom with a cap `size` wide that glows, or with "jelly" for its look, one that's lit from below
fn grow_glowcap(x, y, z, size, high, lean, stem, color, look) {
    solid_stalk(#{ x: x, y: y, z: z, w: 0.235 * size, h: high, top: 0.45, lean_x: lean, color: stem });
    solid_ball(#{ x: x + lean, y: y + high, z: z, w: size, h: 0.53 * size, color: color, look: look });
    if look != "glow" { solid_ball(#{ x: x + lean, y: y + high - 0.08 * size, z: z, w: 0.6 * size, h: 0.27 * size, color: "#ffd86a", look: "glow" }); }
}

/* ---- Large boxes in place of many small ones, which draw and move faster ---- */

// The squares of a map with one of these letters, in as few boxes as it takes: [column, row, how many wide, how many deep]
fn big_boxes(rows, letters) {
    let deep = rows.len(); let wide = rows[0].len();
    let open = [];
    for y in 0..deep { let row = []; for x in 0..wide { row.push(letters.contains(rows[y][x])); } open.push(row); }
    let all = [];
    for y in 0..deep { for x in 0..wide {
        if !open[y][x] { continue; }
        let w = 1; while x + w < wide && open[y][x + w] { w += 1; }
        let h = 1;
        while y + h < deep { let whole = true; for i in x..x + w { if !open[y + h][i] { whole = false; break; } } if !whole { break; } h += 1; }
        for a in y..y + h { for b in x..x + w { open[a][b] = false; } }
        all.push([x, y, w, h]);
    } }
    all
}
// A key that shines, its ring at the top
fn put_key(x, y, z, size, color) {
    for i in 0..10 { let a = i * 0.62832; solid_ball(#{ x: x + sin(a) * 0.13 * size, y: y + (0.14 + cos(a) * 0.13) * size, z: z, size: 0.1 * size, color: color, look: "glow" }); }
    solid_can(#{ x: x, y: y - 0.14 * size, z: z, w: 0.08 * size, h: 0.36 * size, color: color, look: "glow" });
    for i in 0..2 { solid_block(#{ x: x + 0.08 * size, y: y + (i * 0.12 - 0.28) * size, z: z, w: 0.14 * size, h: 0.06 * size, d: 0.06 * size, color: color, look: "glow" }); }
}
