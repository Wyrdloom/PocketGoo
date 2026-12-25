/* ---- Puzzles that are done in moves: their buttons, their stars, and what's said ---- */
// A row of buttons along the bottom, each [id, how wide beside the others, words, words for a screen reader, whether it
// can't be used now]. A sign is drawn for the ids undo, again, hint, wait, rewind, left, right, and flip.

fn riddle_row(items) {
    let whole = 0.0; for it in items { whole += it[1]; }
    let all = []; let x = 0.03; let room = 0.94 - (items.len() - 1) * 0.016; let y = view_height() - 0.165;
    for it in items { let w = room * it[1] / whole; all.push(#{ id: it[0], x: x, y: y, w: w, h: 0.14, label: it[3], says: it[2], off: it.len() > 4 && it[4] }); x += w + 0.016; }
    all
}
// Draws them: `color` for some, by id, and `glows` is the id of one to point at
fn draw_riddle_row(spots, color, glows) {
    for s in spots {
        if s.says == () { continue; }
        if s.id == glows { let by = 0.008 + 0.007 * wave(1.2, 0); rect(s.x - by, s.y - by, s.w + by * 2.0, s.h + by * 2.0, 0.056, paint("star")); }
        rect(s.x, s.y, s.w, s.h, 0.05, color[s.id] ?? paint("shade"));
        let ink = if s.off { fade(paint("light"), 0.35) } else { paint("light") };
        let x = s.x + s.w / 2.0; let y = s.y + 0.05;
        riddle_sign(s.id, x, y, ink);
        text(s.says, x, s.y + 0.111, fits(s.says, s.w - 0.02, 0.04), ink);
    }
}
fn riddle_sign(id, x, y, ink) {
    switch id {
        "undo" => { tube([[x + 0.012, y + 0.026], [x + 0.034, y + 0.026], [x + 0.034, y - 0.012], [x - 0.014, y - 0.012]], 0.011, ink); plain_sign("arrow", x - 0.042, y - 0.032, 0.04, 0.04, ink, 180); }
        "again" => { let points = []; for i in 0..13 { let a = 0.75 + i * 0.42; points.push([x + sin(a) * 0.027, y - cos(a) * 0.027]); } tube(points, 0.011, ink); plain_sign("arrow", x - 0.012, y - 0.047, 0.036, 0.036, ink, 0); }
        "hint" => { oval(x - 0.025, y - 0.034, 0.05, 0.05, paint("star")); plain_rect(x - 0.012, y + 0.014, 0.024, 0.008, ink); plain_rect(x - 0.009, y + 0.025, 0.018, 0.007, ink); }
        "wait" => { ring(x - 0.03, y - 0.03, 0.06, 0.06, 0.009, ink); line(x, y, x, y - 0.018, 0.008, ink); line(x, y, x + 0.013, y + 0.006, 0.008, ink); }
        "rewind" => { for i in 0..2 { plain_sign("arrow", x - 0.05 + i * 0.038, y - 0.031, 0.062, 0.062, ink, 180); } }
        "left" | "right" => { let s = if id == "left" { -1.0 } else { 1.0 }; let points = []; for i in 0..10 { let a = -1.9 + i * 0.36; points.push([x + s * sin(a) * 0.029, y + 0.006 - cos(a) * 0.029]); } tube(points, 0.012, ink); plain_sign("arrow", x + s * 0.029 - 0.02, y - 0.004, 0.04, 0.04, ink, 90); }
        "flip" => { for s in [-1.0, 1.0] { line(x + s * 0.016, y - 0.02, x + s * 0.016, y + 0.02, 0.011, ink); plain_sign("arrow", x + s * 0.016 - 0.018, y + s * 0.02 - 0.018, 0.036, 0.036, ink, if s > 0.0 { 90 } else { -90 }); } }
        _ => ()
    }
}

// 1 to 3 stars for so many moves beside the fewest there can be, and the most moves that still give 3 or 2
fn riddle_most(stars, least) { if stars == 3 { least + max(least / 8, 1) } else { least * 8 / 5 + 2 } }
fn riddle_stars(used, least) { if used <= riddle_most(3, least) { 3 } else if used <= riddle_most(2, least) { 2 } else { 1 } }
// Across the top: the map's button, the level's name, how many moves, and the stars that would give
fn draw_riddle_top(map, name, words, stars) {
    draw_map_button(map);
    badge(name, 0.17, 0.03, 0.36); badge(words, 0.545, 0.03, 0.235);
    star_badge(stars, 0.795, 0.03, 0.175);
}
// How a level went, for its last card: "In 12 steps and 2 hints. 3 stars take 9."
fn riddle_tells(moves, word, hints, least) {
    let words = "In " + moves + " " + word + (if moves == 1 { "" } else { "s" }) + if hints > 0 { " and " + hints + if hints == 1 { " hint." } else { " hints." } } else { "." };
    let stars = riddle_stars(moves + hints, least);
    if stars < 3 { words += " " + counted((stars + 1), "star") + " take " + riddle_most(stars + 1, least) + "."; }
    words
}
// Which way an arrow key goes (0 up, 1 right, 2 down, 3 left), or -1
fn key_way(key) { ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"].index_of(key) }
// In on_frame: a way whose key has been held long enough for another step, or -1. The state needs held: 0.0
fn held_way(seconds, pace) {
    let way = -1;
    for w in 0..4 { if held(["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"][w]) { way = w; } }
    if way < 0 { this.held = 0.0; return -1; }
    this.held += seconds;
    if this.held < 0.32 { return -1; }
    this.held -= pace;
    way
}
// A golden arrow in the scene, beside a place and pointing away from it
fn draw_way(x, y, z, way, color) {
    let d = [[0, -1], [1, 0], [0, 1], [-1, 0]][way]; let on = 0.1 + wave(2.0, 0) * 0.07;
    for i in 0..2 {
        let mx = x + d[0] * (0.62 + i * 0.3 + on); let mz = z + d[1] * (0.62 + i * 0.3 + on);
        for n in -2..=2 { let back = abs(n) * 0.09; solid_ball(#{ x: mx - d[0] * back + d[1] * n * 0.1, y: y, z: mz - d[1] * back + d[0] * n * 0.1, size: 0.16, color: color, look: "glow" }); }
    }
}

// For a puzzle on a grid with a Hint button at the bottom left: a few words beside the button, cells ringed in a color that
// breathes, and how many hints it took, for the end
fn draw_nudge(words) {
    let y = view_height() - 0.122;
    rect(0.25, y, 0.735, 0.11, 0.035, paint("panel"));
    text_box(words, 0.27, y + 0.004, 0.695, 0.1, 0.042, paint("ink"));
}
fn ring_cells(cells, color) {
    for at in cells { let c = cell(at[0], at[1]); let by = c.w * (0.03 + 0.03 * wave(1.6, 0)); frame(c.x - by, c.y - by, c.w + by * 2.0, c.h + by * 2.0, c.w * 0.22, 0.014, color); }
}
fn with_hints(n) { if n == () || n == 0 { "" } else if n == 1 { " With 1 hint." } else { " With " + counted(n, "hint") + "." } }
