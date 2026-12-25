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
