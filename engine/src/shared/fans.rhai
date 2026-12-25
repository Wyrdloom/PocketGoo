/* ---- Goos who watch, and cheer ---- */
// draw_stand(#{ x, y, z, turn, seats, rows, glad }) sets down steps with benches and the goos on them. `turn` is which way they
// face, as for a goo: 0 is toward the viewer, 90 to the right, and -90 to the left. `x`, `y`, and `z` are the middle of the
// first row, on the ground.
//
// `glad` is how much they cheer now: 0 is quiet watching, and at 1 all of them jump with their flags up. Work it out from what
// just happened, such as `if this.note_time > 0.0 { 1.0 } else { 0.0 }`, so there's nothing to keep. `sad: true` has them groan
// for a moment instead, though they're never against the player for long.
//
// More that may be set: `size` of a goo (0.8), `gap` between seats, `full`, the part of the seats that's taken (0.85),
// `color` of the benches, `colors` of the goos, such as a team's, `flags: false` for none, `key`, a
// number that makes one stand's goos unlike another's, and `steps: false` where the game draws its own.
//
// draw_fans(places, map) draws only the goos, for those who stand about, where places are [x, y, z] of each, or [x, y, z, turn].
// They stay where they are, so change `key` with the places.
//
// Each goo moves by itself, 12 times a second, and they take turns, so a crowd costs little (see engine/src/fans.rs).

fn draw_stand(map) {
    let size = map.size ?? 0.8; let gap = map.gap ?? size * 1.2; let rows = map.rows ?? 2; let seats = map.seats ?? 6; let turn = (map.turn ?? 0.0) * 1.0;
    let deep = size * 1.25; let rise = size * 0.6; let wide = seats * gap + size * 0.3; let seat = size * 0.42;
    if map.steps != false {
        let color = map.color ?? "#ffffff"; let name = "stand " + seats + " " + rows + " " + size + " " + gap + " " + color;
        if model(name) {
            for r in 0..rows {
                // (A step, and on it a bench with a rounded seat and two feet)
                if r > 0 { solid_block(#{ x: 0, y: r * rise / 2.0, z: -r * deep, w: wide, h: r * rise, d: deep, round: 0.05, color: mix(color, "#2a2050", 0.3) }); }
                solid_block(#{ x: 0, y: r * rise + seat - size * 0.07, z: -r * deep, w: wide, h: size * 0.14, d: size * 0.72, round: size * 0.06, color: color });
                for s in [-1, 1] { solid_block(#{ x: s * (wide / 2.0 - size * 0.4), y: r * rise + seat * 0.4, z: -r * deep, w: size * 0.16, h: seat * 0.8, d: size * 0.5, round: 0.03, color: mix(color, "#2a2050", 0.45) }); }
            }
            end_model();
        }
        solid_model(name, #{ x: map.x, y: map.y, z: map.z, turn: turn });
    }
    let key = map.key ?? 0; let name = "fans " + key + " " + seats + " " + rows + " " + size + " " + gap + (map.colors ?? "");
    if !has_fans(name) {
        let full = map.full ?? 0.85;
        make_fans(name);
        for r in 0..rows { for i in 0..seats {
            if luck(key * 97 + r * 31 + i + 5) > full { continue; }
            add_fan(name, fan(key * 5 + i * 3 + r * 7, key * 53 + r * 17 + i, #{ x: (i - (seats - 1) / 2.0) * gap + (luck(key * 13 + r * 7 + i) - 0.5) * gap * 0.16, y: r * rise + seat, z: -r * deep, turn: (luck(key + r * 5 + i + 60) - 0.5) * 40.0 }, map));
        } }
    }
    solid_fans(name, #{ x: map.x, y: map.y, z: map.z, turn: turn, glad: map.glad ?? 0.0, sad: map.sad ?? false });
}

fn draw_fans(places, map) {
    let name = "fans about " + (map.key ?? 0) + " " + places.len() + (map.colors ?? "");
    if !has_fans(name) {
        let key = map.key ?? 0;
        make_fans(name);
        for i in 0..places.len() { let p = places[i]; add_fan(name, fan(key * 5 + i * 3, key * 53 + i, #{ x: p[0], y: p[1], z: p[2], turn: if p.len() > 3 { p[3] } else { map.turn ?? 0.0 } }, map)); }
    }
    solid_fans(name, #{ glad: map.glad ?? 0.0, sad: map.sad ?? false });
}

// One of them, for add_fan: which looks it has, and what sets it apart. (A crowd keeps a copy of each look, so three names do
// for the models of all of them, each made again for the next)
fn fan(kind, own, at, map) {
    kind %= 12; let colors = map.colors ?? ["#ff8a5c", "#8fd160", "#58b8f0", "#ffd23f", "#c08fff", "#ff8ab0", "#5fd0b0"];
    let color = colors[(kind + own) % colors.len()]; let flag = map.flags != false && kind % 4 == 1;
    // (Every one a version of its own, whatever its color)
    let version = own * 12 + kind + 1; for c in color.to_chars() { version = (version * 31 + c.to_int()) % 1000000007; }
    for mood in ["happy", "joy", "sad"] {
        if model("a fan " + mood, version) {
            solid_goo(#{ x: 0, y: 0, z: 0, size: 1.0, color: color, eyes: ["round", "round", "one", "round", "slits"][kind % 5], mood: mood, wears: [["party_hat"], [], ["sprout"], ["beanie"], ["scarf"], [], ["cat_ears"], ["bow"], ["headphones"], [], ["bunny_ears"], ["glasses"]][kind] });
            if flag {
                let y = if mood == "joy" { 0.45 } else { 0.1 };
                solid_can(#{ x: 0.56, y: y + 0.42, z: 0, w: 0.06, h: 0.85, color: "#ffffff" });
                solid_block(#{ x: 0.81, y: y + 0.66, z: 0, w: 0.48, h: 0.31, d: 0.04, round: 0.02, color: ["#ff5f8f", "#ffd23f", "#4aa8f5"][kind / 4 % 3] });
                solid_block(#{ x: 0.81, y: y + 0.66, z: 0, w: 0.49, h: 0.09, d: 0.05, round: 0.02, color: "#ffffff" });
            }
            end_model();
        }
    }
    at.size = (map.size ?? 0.8) * (0.86 + luck(own + 1) * 0.24); at.own = luck(own + 2); at.keen = luck(own + 40);
    at.quiet = "a fan happy"; at.glad = "a fan joy"; at.sad = "a fan sad";
    at
}
