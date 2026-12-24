// Tile Pairs: take away matching tiles that are free to slide out. `tiles` has each one's row, column, layer, and face,
// which is -1 once it's gone.

fn layers() { [[6, 8, 0, 0], [4, 6, 1, 1], [2, 4, 2, 2]] }

fn start(puzzle) {
    let game = #{ tiles: [], picked: -1, hint: [], mixes: 0 };
    for z in 0..3 {
        let l = layers()[z];
        for r in 0..l[0] { for c in 0..l[1] { game.tiles.push(#{ row: r + l[2], col: c + l[3], z: z, face: 0 }); } }
    }
    let faces = [];
    for i in 0..game.tiles.len() / 2 { faces.push(i % 20); }
    game.lay(shuffled(faces));
    game
}

// Where tiles still are, by layer, row, and column.
fn standing() {
    let there = [table(8, 10, -1), table(8, 10, -1), table(8, 10, -1)];
    for i in 0..this.tiles.len() {
        let t = this.tiles[i];
        if t.face >= 0 { there[t.z][t.row][t.col] = i; }
    }
    there
}

fn free(there, t) {
    if t.z < 2 && there[t.z + 1][t.row][t.col] >= 0 { return false; }
    let row = there[t.z][t.row];
    t.col == 0 || row[t.col - 1] < 0 || row[t.col + 1] < 0
}

// Gives the tiles left their faces two at a time, in an order they can be taken away, so there's always a way through.
fn lay(faces) {
    for attempt in 0..30 {
        let there = this.standing();
        let left = [];
        for i in 0..this.tiles.len() { if this.tiles[i].face >= 0 { left.push(i); } }
        let given = [];
        while left.len() > 0 {
            let open = [];
            for i in left { if free(there, this.tiles[i]) { open.push(i); } }
            if open.len() < 2 { break; }
            open = shuffled(open);
            for n in 0..2 {
                let t = this.tiles[open[n]];
                there[t.z][t.row][t.col] = -1;
                left.remove(left.index_of(open[n]));
                given.push([open[n], faces[given.len() / 2]]);
            }
        }
        if left.len() == 0 {
            for pair in given { this.tiles[pair[0]].face = pair[1]; }
            return true;
        }
    }
    false
}

fn box(t) { #{ x: 0.02 + t.col * 0.119 - t.z * 0.008, y: 0.05 + t.row * 0.15 - t.z * 0.012, w: 0.119, h: 0.15 } }

fn face_name(face) { if face < 11 { setting("faces").split(" ")[face] } else { "" + (face - 10) } }

fn spots() {
    let there = this.standing();
    let list = [];
    for i in 0..this.tiles.len() {
        let t = this.tiles[i];
        if t.face >= 0 && free(there, t) {
            let b = box(t);
            list.push(#{ id: "" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: face_name(t.face) + (if this.picked == i { ", chosen" } else { "" }) });
        }
    }
    list
}

fn on_spot(id) {
    let i = parse_int(id);
    this.hint = [];
    if this.picked == i { this.picked = -1; return "keep"; }
    if this.picked < 0 || this.tiles[this.picked].face != this.tiles[i].face {
        this.picked = i;
        sound("pick");
        return "keep";
    }
    for n in [i, this.picked] { let b = box(this.tiles[n]); burst(b.x + b.w / 2, b.y + b.h / 2, "gold", 12); }
    this.tiles[i].face = -1;
    this.tiles[this.picked].face = -1;
    this.picked = -1;
    sound("pair");
    true
}

// Two free tiles that match, or an empty list.
fn pair() {
    let seen = #{};
    for spot in this.spots() {
        let i = parse_int(spot.id);
        let face = "" + this.tiles[i].face;
        if face in seen { return [seen[face], i]; }
        seen[face] = i;
    }
    []
}

fn on_button(id) {
    this.picked = -1;
    this.hint = [];
    if id == "hint" { this.hint = this.pair(); return "keep"; }
    let faces = [];
    let seen = [];
    for t in this.tiles {
        if t.face < 0 { continue; }
        // One of each pair
        let at = seen.index_of(t.face);
        if at >= 0 { seen.remove(at); faces.push(t.face); } else { seen.push(t.face); }
    }
    if !this.lay(shuffled(faces)) { return false; }
    this.mixes += 1;
    sound("pick");
    true
}

fn left() { let count = 0; for t in this.tiles { if t.face >= 0 { count += 1; } } count }

fn finished() { this.left() == 0 }

fn status() { if this.pair().len() == 0 { "No free tiles match. Press Mix, or undo." } else { "Tiles left: " + this.left() } }

// A small face for a picture, around a point
fn eyes(x, y, w, open, n) {
    let shut = if open { max(0.15, min(1.0, (1.0 - abs(wave(0.8, n * 1.9))) * 22.0)) } else { 0.15 };
    for side in [-1, 1] {
        plain_oval(x + side * w * 0.17 - w * 0.075, y - w * 0.1 * shut, w * 0.15, w * 0.2 * shut, "lash");
        if shut > 0.5 { plain_oval(x + side * w * 0.17 - w * 0.03, y - w * 0.075, w * 0.055, w * 0.06, "#ffffff"); }
    }
    line(x - w * 0.07, y + w * 0.15, x, y + w * 0.19, w * 0.035, "lash");
    line(x, y + w * 0.19, x + w * 0.07, y + w * 0.15, w * 0.035, "lash");
}

fn draw() {
    let there = this.standing();
    let inks = ["blue", "red", "green", "violet", "brown"];
    let names = setting("pictures").split(" ");
    for i in 0..this.tiles.len() {
        let t = this.tiles[i];
        if t.face < 0 { continue; }
        let b = box(t);
        let open = free(there, t);
        let up = glide("t" + i, if this.picked == i { 0.014 } else { 0.0 });
        b.y -= up;
        lift(0.004 + up);
        plain_rect(b.x + 0.004, b.y + 0.008, b.w, b.h, 0.014, "edge");
        rect(b.x + 0.002, b.y + 0.002, b.w - 0.004, b.h - 0.004, 0.014, if this.picked == i || this.hint.contains(i) { "glow" } else { "face" });
        // (What another tile covers is only drawn when that one is lifted)
        let over = if t.z < 2 { there[t.z + 1][t.row][t.col] } else { -1 };
        if over >= 0 && over != this.picked { plain_rect(b.x + 0.002, b.y + 0.002, b.w - 0.004, b.h - 0.004, 0.014, "shade"); continue; }
        if t.face < 11 && names[t.face] == "goo" { goo(#{ name: "tile" + i, x: b.x + 0.017, y: b.y + 0.032, w: 0.085, h: 0.084, color: "green" }); } else if t.face < 11 { 
            // The ones you can take stir: the sun turns, the heart beats, and the fish swims
            let what = names[t.face];
            let w = if open { wave(1.6, i * 0.8) } else { 0.0 };
            let turn = switch what { "sun" => w * 14.0, "leaf" | "moon" | "mushroom" | "star" => w * 6.0, "fish" => w * 4.0, "bolt" => w * 3.0, _ => 0.0 };
            let big = switch what { "heart" => 1.0 + w * 0.06, "drop" => 1.0 + w * 0.04, _ => 1.0 };
            let side = switch what { "fish" | "cloud" => w * 0.004, _ => 0.0 };
            picture(what, b.x + 0.0595 - 0.0385 * big + side, b.y + 0.074 - 0.04 * big, 0.077 * big, 0.08 * big, "green", turn);
            // (The fish has a face already)
            let at = switch what { "fish" => (), "drop" | "heart" => [0.0, if what == "drop" { 0.09 } else { -0.08 }], "mushroom" => [0.0, -0.16], "cloud" => [0.0, 0.06], "moon" => [-0.16, 0.0], _ => [0.0, 0.02] };
            if at != () { eyes(b.x + 0.0595 + side + at[0] * 0.077, b.y + 0.074 + at[1] * 0.08, 0.062, open, i); }
        } else {
            goo(#{ x: b.x + 0.006, y: b.y + 0.022, w: b.w - 0.012, h: b.h - 0.03, color: mix(inks[(t.face - 11) % 5], "#ffffff", 0.62), mood: if open { "happy" } else { "asleep" }, face: 0.52 });
            text(t.face - 10, b.x + b.w / 2, b.y + b.h * 0.66, 0.078, inks[(t.face - 11) % 5]);
        }
        if !open { plain_rect(b.x + 0.002, b.y + 0.002, b.w - 0.004, b.h - 0.004, 0.014, "shade"); }
    }
}
