/* ---- Things that stand about in many games ---- */

// A fire that licks and sways, standing at y, about `size` across and a bit taller. `cold` makes it blue
fn draw_flames(x, y, z, size) { draw_flames(x, y, z, size, false); }
fn draw_flames(x, y, z, size, cold) {
    let colors = if cold { ["#3f7dff", "#58b4ff", "#c8f2ff"] } else { ["#ff6a1f", "#ff9d2a", "#ffe07a"] };
    let key = x * 1.7 + z * 2.3;
    // (The outer tongues bend out, then in at the tip as the fire draws them up, and the hot middle is before them)
    for k in 0..5 {
        let a = k * 1.2566 + 0.5; let out = if k == 0 { 0.0 } else { 0.2 };
        let high = (if k == 0 { 1.25 } else { 0.72 + (k % 3) * 0.12 }) * (1.0 + wave(5.3 + k * 0.9, key + k) * 0.16);
        solid_stalk(#{ x: x + sin(a) * out * size, y: y, z: z + cos(a) * out * size * 0.7, w: (if k == 0 { 0.5 } else { 0.36 }) * size, h: high * size, top: 0.02, lean_x: (wave(3.7 + k * 0.6, key + k * 2) * 0.16 - sin(a) * out * 0.4) * size, color: colors[k % 2], look: "glow" });
    }
    for k in 0..2 { solid_stalk(#{ x: x + (k * 0.2 - 0.1) * size, y: y, z: z + 0.2 * size, w: 0.26 * size, h: (0.62 - k * 0.16 + wave(6.1 + k, key + k) * 0.08) * size, top: 0.02, lean_x: wave(4.4 + k, key) * 0.08 * size, color: colors[2], look: "glow" }); }
}

// A jar of clear glass, standing at y, with a thick foot, an open lip, and light on its side. Draw what it holds first.
// (Less than half of what's behind it is hidden, since anything more solid casts a shadow)
fn draw_jar(x, y, z, w, h) {
    solid_can(#{ x: x, y: y + h * 0.5, z: z, w: w, h: h, round: w * 0.1, color: "#d8efff38" });
    solid_can(#{ x: x, y: y + w * 0.035, z: z, w: w * 1.02, h: w * 0.07, round: w * 0.03, color: "#d8efff7c" });
    // (Each piece of the lip is a short rod, so the mouth is open)
    let r = w * 0.52;
    for k in 0..12 { let a = k * 30.0; solid_can(#{ x: x + sin(a.to_radians()) * r, y: y + h, z: z + cos(a.to_radians()) * r, w: w * 0.07, h: w * 0.29, turn: a, roll: 90, round: w * 0.03, color: "#e8f6ff7c" }); }
    solid_block(#{ x: x - w * 0.35, y: y + h * 0.52, z: z + w * 0.37, w: w * 0.07, h: h * 0.66, d: w * 0.02, turn: -43, round: w * 0.03, color: "#ffffff7c" });
}

// A treasure chest that faces the front, standing at y: a hollow box `size` wide with an arched lid of staves, hinged at its
// back. `open` goes from 0, shut, to 1. What's in it goes at y + size * 0.3 or higher
fn draw_chest(x, y, z, size, open, color, band) {
    let w = size; let h = size * 0.46; let d = size * 0.62; let t = size * 0.07; let dark = mix(color, "#1a1030", 0.5);
    for s in [-1, 1] {
        put_box(x, y + h / 2.0, z + s * (d - t) / 2.0, w, h, t, color, t * 0.25); put_box(x + s * (w - t) / 2.0, y + h / 2.0, z, t, h, d - 0.01, color, t * 0.25);
        for f in [-1, 1] { put_box(x + s * w * 0.32, y + h / 2.0, z + f * d / 2.0, w * 0.11, h * 1.03, t * 0.5, band, t * 0.12); }
    }
    put_box(x, y + h * 0.3, z, w - t, h * 0.5, d - t, dark);
    // The lid's pieces are placed around its hinge, and turned with it
    let turn = open * 105.0; let c = cos(turn.to_radians()); let e = sin(turn.to_radians()); let r = d / 2.0; let n = 7; let wide = 2.0 * r * 0.2282 * 1.05;
    // (Each: across, up, and out from the hinge, how wide, high, and deep, its own tilt, and its color)
    let all = [[0.0, t * 0.3, r, w - 0.02 * size, t * 0.6, d - t, 0.0, dark]];
    for i in 0..n {
        let a = 180.0 * (i + 0.5) / n; let up = sin(a.to_radians()); let out = cos(a.to_radians());
        all.push([0.0, up * (r - t / 2.0), r + out * (r - t / 2.0), w, t, wide, 90.0 - a, color]);
        for s in [-1, 1] { all.push([s * w * 0.32, up * r, r + out * r, w * 0.11, t * 0.5, wide * 1.08, 90.0 - a, band]); }
    }
    for s in [-1, 1] { for i in 0..4 { let up = r * (i + 0.5) / 4.0 * 0.93; all.push([s * (w - t) / 2.0, up, r, t * 0.8, r / 4.0, 2.0 * sqrt(max(r * r * 0.9 - (up + r * 0.1) * (up + r * 0.1), 0.0001)), 0.0, color]); } }
    all.push([0.0, 0.0, d + t * 0.2, w * 0.16, h * 0.34, t * 0.7, 0.0, band]);
    for p in all { solid_block(#{ x: x + p[0], y: y + h + p[2] * e + p[1] * c, z: z - r + p[2] * c - p[1] * e, w: p[3], h: p[4], d: p[5], tilt: p[6] - turn, round: t * 0.15, color: p[7] }); }
}

/* ---- Treasure, each around its own middle and about 1 high, for a kept model. Size and turn it as it's set down ---- */

// A sword, point up. `tier` 1 is plain steel, 2 has a gold guard, and 3 a blade that shines
fn draw_sword(tier) {
    let blade = if tier > 2 { "#bff4ff" } else { "#dfe8f2" }; let edge = if tier > 2 { "#ffffff" } else { "#f8fcff" }; let gold = if tier > 1 { "#ffc83d" } else { "#8d97a8" };
    // (Two halves that meet at a ridge catch the light on one side at a time)
    for s in [-1, 1] { solid_block(#{ x: s * 0.042, y: 0.16, w: 0.09, h: 0.6, d: 0.05, turn: s * 24, color: if s > 0 { blade } else { edge }, round: 0.008 }); }
    solid_can(#{ y: 0.53, w: 0.165, h: 0.16, d: 0.06, top: 0.02, color: edge });
    solid_block(#{ y: 0.14, w: 0.028, h: 0.5, d: 0.085, round: 0.01, color: if tier > 2 { "#7fe3ff" } else { "#b4c1d3" } });
    // The guard's arms bend up toward the blade
    solid_block(#{ y: -0.17, w: 0.24, h: 0.09, d: 0.14, round: 0.03, color: gold });
    for s in [-1, 1] { solid_can(#{ x: s * 0.18, y: -0.145, w: 0.085, h: 0.2, roll: s * 68, round: 0.03, color: gold }); solid_ball(#{ x: s * 0.28, y: -0.105, size: 0.11, color: gold }); }
    solid_ball(#{ y: -0.17, z: 0.075, size: 0.1, color: if tier > 2 { "#4fd8ff" } else { "#ef4d63" }, look: "jelly" });
    solid_can(#{ y: -0.32, w: 0.075, h: 0.24, color: "#5a3a7a" });
    for k in 0..4 { solid_can(#{ y: -0.24 - k * 0.055, w: 0.09, h: 0.022, roll: 14, color: "#8a64b4" }); }
    solid_ball(#{ y: -0.47, size: 0.13, color: gold });
}

// A round flask with a cork, half full, and bubbles in it
fn draw_potion(color) {
    let deep = mix(color, "#3a0f3a", 0.25);
    solid_ball(#{ y: -0.16, w: 0.56, h: 0.52, d: 0.56, color: color, look: "jelly" });
    solid_can(#{ y: 0.0, w: 0.4, h: 0.025, color: mix(color, "#ffffff", 0.5), look: "jelly" });
    solid_ball(#{ y: -0.13, w: 0.66, h: 0.64, d: 0.66, color: "#e4f5ff48" });
    solid_can(#{ y: 0.24, w: 0.22, h: 0.26, round: 0.03, color: "#e4f5ff70" });
    solid_can(#{ y: 0.33, w: 0.3, h: 0.06, round: 0.025, color: "#e9f7ff" });
    solid_can(#{ y: 0.42, w: 0.19, h: 0.17, top: 1.15, round: 0.03, color: "#c98f56" });
    // A cord around its neck with a tag, and light on the glass
    solid_can(#{ y: 0.15, w: 0.27, h: 0.05, round: 0.02, color: "#ffc83d" });
    solid_ball(#{ x: 0.02, y: 0.08, z: 0.17, w: 0.13, h: 0.15, d: 0.06, color: "#ffc83d" });
    solid_ball(#{ x: -0.17, y: 0.02, z: 0.245, w: 0.09, h: 0.19, d: 0.03, roll: 28, turn: -34, color: "#ffffff" });
    for b in [[0.08, -0.1, 0.27, 0.07], [-0.03, -0.24, 0.27, 0.05], [0.14, -0.25, 0.23, 0.045]] { solid_ball(#{ x: b[0], y: b[1], z: b[2], size: b[3], color: mix(color, "#ffffff", 0.65) }); }
    solid_can(#{ y: -0.42, w: 0.36, h: 0.05, round: 0.02, color: deep });
}

// A plump heart with light on one side
fn draw_heart(color) {
    for s in [-1, 1] { solid_ball(#{ x: s * 0.135, y: 0.03, w: 0.55, h: 0.8, d: 0.42, roll: s * 40, color: color, look: "jelly" }); }
    solid_ball(#{ x: -0.24, y: 0.21, z: 0.16, w: 0.12, h: 0.2, d: 0.08, roll: -36, color: mix(color, "#ffffff", 0.75) });
}

// An old key, its ring at the top with a jewel in it
fn draw_key(color) {
    let dark = mix(color, "#7a3a00", 0.35);
    for k in 0..14 { let a = k * 0.4488; solid_can(#{ x: sin(a) * 0.17, y: 0.28 + cos(a) * 0.17, w: 0.085, h: 0.1, roll: a * 57.29578 + 90.0, round: 0.03, color: color }); }
    for k in 0..3 { let a = k * 2.0944; solid_ball(#{ x: sin(a) * 0.23, y: 0.28 + cos(a) * 0.23, size: 0.12, color: color }); }
    solid_ball(#{ y: 0.28, w: 0.19, h: 0.19, d: 0.1, color: "#ef4d63", look: "jelly" });
    solid_can(#{ y: 0.05, w: 0.17, h: 0.06, round: 0.02, color: dark }); solid_can(#{ y: 0.0, w: 0.13, h: 0.05, round: 0.02, color: color });
    solid_can(#{ y: -0.2, w: 0.09, h: 0.46, round: 0.03, color: color }); solid_ball(#{ y: -0.43, size: 0.12, color: color });
    for t in [[-0.23, 0.17], [-0.36, 0.22]] { solid_block(#{ x: t[1] / 2.0 + 0.02, y: t[0], w: t[1], h: 0.085, d: 0.07, round: 0.015, color: color }); solid_block(#{ x: t[1] - 0.01, y: t[0] - 0.045, w: 0.06, h: 0.07, d: 0.07, round: 0.012, color: dark }); }
}

// A coin with a rim and a star, standing up
fn draw_coin(color) {
    solid_can(#{ w: 0.9, h: 0.13, tilt: 90, round: 0.04, color: mix(color, "#7a3a00", 0.25) });
    for s in [-1, 1] { solid_can(#{ z: s * 0.03, w: 0.74, h: 0.1, tilt: 90, round: 0.03, color: color }); }
    solid_star(#{ w: 0.46, h: 0.46, d: 0.24, color: mix(color, "#ffffff", 0.45) });
}

// A cut gem, wide above and pointed below
fn draw_gem(color) {
    let pale = mix(color, "#ffffff", 0.45);
    solid_can(#{ y: 0.21, w: 0.92, h: 0.24, top: 0.62, sides: 6, color: pale, look: "jelly" });
    solid_can(#{ y: -0.2, w: 0.92, h: 0.58, top: 0.03, sides: 6, tilt: 180, color: color, look: "jelly" });
    solid_can(#{ y: 0.335, w: 0.54, h: 0.02, sides: 6, color: mix(color, "#ffffff", 0.8) });
}

// The lock on the front of a chest or a door, with its keyhole
fn draw_lock(x, y, z, size) {
    solid_block(#{ x: x, y: y, z: z, w: size, h: size * 1.1, d: size * 0.28, round: size * 0.12, color: "#ffc83d" });
    solid_block(#{ x: x, y: y, z: z + size * 0.05, w: size * 0.8, h: size * 0.88, d: size * 0.26, round: size * 0.1, color: "#ffe07a" });
    solid_can(#{ x: x, y: y + size * 0.12, z: z + size * 0.18, w: size * 0.28, h: size * 0.06, tilt: 90, color: "#3a2140" });
    solid_can(#{ x: x, y: y - size * 0.13, z: z + size * 0.18, w: size * 0.2, h: size * 0.36, top: 0.45, d: size * 0.06, color: "#3a2140" });
}

// What a chest is full of: coins in a heap, gems, and a string of pearls over its edge. `wide` across, standing at y
fn draw_hoard(x, y, z, wide) {
    solid_ball(#{ x: x, y: y, z: z, w: wide, h: wide * 0.42, d: wide * 0.55, color: "#ffb92e" });
    for k in 0..16 { let a = k * 2.4; let out = sqrt((k + 0.5) / 16.0) * 0.4; solid_can(#{ x: x + sin(a) * out * wide, y: y + (0.2 - out * out * 0.7) * wide, z: z + cos(a) * out * wide * 0.55, w: wide * 0.17, h: wide * 0.035, tilt: sin(k * 1.7) * 34.0, roll: cos(k * 2.3) * 34.0, round: wide * 0.012, color: ["#ffd84f", "#ffc22e", "#ffe88a"][k % 3] }); }
    let i = 0;
    for g in [[-0.24, 0.17, 0.13, "#ef4d63"], [0.2, 0.2, 0.12, "#3dc7ff"], [0.03, 0.26, -0.02, "#5fe08a"]] { solid_can(#{ x: x + g[0] * wide, y: y + g[1] * wide, z: z + g[2] * wide, w: wide * 0.17, h: wide * 0.15, top: 0.35, sides: 6, tilt: i * 25 - 20, roll: 24 - i * 30, color: g[3], look: "jelly" }); i += 1; }
    for k in 0..7 { solid_ball(#{ x: x + (0.12 + k * 0.045) * wide, y: y + (0.12 - (k - 2) * (k - 2) * 0.012) * wide, z: z + (0.22 + k * 0.02) * wide, size: wide * 0.075, color: "#fff4ea" }); }
}

// A crate standing at y, `size` wide: planks held by a frame, a slat across each side, and nails. Make it in a model, and turn that
fn draw_crate(x, y, z, size, color) {
    let s = size; let t = s * 0.13; let half = (s - t) / 2.0; let dark = mix(color, "#24122c", 0.42); let pale = mix(color, "#fff0d0", 0.22);
    put_box(x, y + s * 0.47, z, s * 0.9, s * 0.86, s * 0.9, dark, s * 0.02);
    // (Boards on its top and its sides, with dark gaps between them)
    for i in 0..4 { let o = (i - 1.5) * s * 0.2; solid_block(#{ x: x + o, y: y + s * 0.905, z: z, w: s * 0.185, h: s * 0.06, d: s * 0.8, round: s * 0.02, color: if i % 2 == 0 { color } else { mix(color, dark, 0.18) }, look: "wood" }); }
    for f in [-1, 1] {
        for i in 0..3 { let up = y + s * (0.27 + i * 0.22); let c = if i % 2 == 0 { color } else { mix(color, dark, 0.18) };
            solid_block(#{ x: x, y: up, z: z + f * s * 0.45, w: s * 0.8, h: s * 0.2, d: s * 0.04, round: s * 0.015, color: c, look: "wood" });
            solid_block(#{ x: x + f * s * 0.45, y: up, z: z, w: s * 0.04, h: s * 0.2, d: s * 0.8, round: s * 0.015, color: c, look: "wood" });
        }
        solid_block(#{ x: x, y: y + s * 0.49, z: z + f * s * 0.475, w: s * 0.98, h: s * 0.11, d: s * 0.05, roll: 41, round: s * 0.02, color: pale, look: "wood" });
        solid_block(#{ x: x + f * s * 0.475, y: y + s * 0.49, z: z, w: s * 0.05, h: s * 0.11, d: s * 0.98, tilt: 41, round: s * 0.02, color: pale, look: "wood" });
    }
    for a in [-1, 1] { for b in [-1, 1] {
        solid_block(#{ x: x + a * half, y: y + s * 0.5, z: z + b * half, w: t, h: s, d: t, round: s * 0.03, color: pale, look: "wood" });
        solid_block(#{ x: x, y: y + (if a > 0 { s - t / 2.0 } else { t / 2.0 }), z: z + b * half, w: s - t, h: t, d: t * 0.96, round: s * 0.03, color: pale, look: "wood" });
        solid_block(#{ x: x + b * half, y: y + (if a > 0 { s - t / 2.0 } else { t / 2.0 }), z: z, w: t * 0.96, h: t, d: s - t, round: s * 0.03, color: pale, look: "wood" });
        put_ball(x + a * half, y + s, z + b * half, s * 0.06, "#cdd3e6"); put_ball(x + a * half, y + s * 0.93, z + b * s * 0.5, s * 0.06, "#cdd3e6");
    } }
}

// A barrel standing at y, `w` wide at its belly: staves that bulge, three hoops, and a lid set down inside its rim
fn draw_barrel(x, y, z, w, h, color, band) {
    let n = 14; let dark = mix(color, "#24122c", 0.4); let r = w * 0.44;
    solid_can(#{ x: x, y: y + h * 0.25, z: z, w: w * 0.78, h: h * 0.5, top: 1.13, color: dark }); solid_can(#{ x: x, y: y + h * 0.7, z: z, w: w * 0.88, h: h * 0.42, top: 0.9, color: dark });
    for i in 0..n { let a = i * 360.0 / n; let q = a.to_radians(); let c = if i % 2 == 0 { color } else { mix(color, dark, 0.22) };
        // (Each stave is two boards that meet at the belly)
        for s in [-1, 1] { solid_block(#{ x: x + sin(q) * r * 0.97, y: y + h * (0.5 + s * 0.25), z: z + cos(q) * r * 0.97, w: w * 0.2, h: h * 0.515, d: w * 0.07, turn: a, tilt: s * -7, round: w * 0.02, color: c, look: "wood" }); }
    }
    for b in [[0.08, 0.875], [0.5, 1.0], [0.92, 0.875]] { solid_can(#{ x: x, y: y + h * b[0], z: z, w: w * b[1] * 1.03, h: h * 0.09, round: h * 0.015, color: band }); }
    solid_can(#{ x: x, y: y + h * 0.965, z: z, w: w * 0.74, h: h * 0.02, color: mix(color, "#fff0d0", 0.25), look: "wood" });
}

// An open woven basket standing at y, `w` wide at its rim: rows of strips that go over and under, and a thick rim. What's in
// it goes at y + h
fn draw_basket(x, y, z, w, h, color) {
    let rows = max((h / w * 6.0).round().to_int(), 3); let dark = mix(color, "#24122c", 0.45); let pale = mix(color, "#fff4e2", 0.32); let step = h / rows;
    solid_can(#{ x: x, y: y + h * 0.48, z: z, w: w * 0.76, h: h * 0.94, top: 1.2, color: dark });
    for r in 0..rows { let far = w * (0.4 + 0.075 * (r + 0.5) / rows); for i in 0..12 { let a = i * 30.0 + r * 15.0; let q = a.to_radians(); solid_block(#{ x: x + sin(q) * far, y: y + step * (r + 0.5), z: z + cos(q) * far, w: w * 0.215, h: step * 0.88, d: w * 0.07, round: step * 0.16, turn: a, tilt: 8, color: if (i + r) % 2 == 0 { color } else { pale } }); } }
    for i in 0..16 { let a = i * 22.5; let q = a.to_radians(); solid_ball(#{ x: x + sin(q) * w * 0.49, y: y + h, z: z + cos(q) * w * 0.49, w: w * 0.225, h: w * 0.13, d: w * 0.13, turn: a, roll: 14, color: pale }); }
}
