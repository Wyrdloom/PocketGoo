/* ---- A paper to draw on: brushes, colors, undo, a pen for keys and controllers, and drawings as links ---- */
// The state has `art: new_sketch()`, and content has `inks`, twelve colors. A drawing is made of the engine's strokes, which
// drawing(this.sketch_all(), ...) shows. The game says where its paper is, by giving places on it, each [x, y] from 0 to 1:
// this.sketch_down(at) in on_press, sketch_move(at) in on_move, sketch_up() in on_release, sketch_frame(seconds) in on_frame,
// and sketch_key(key) in on_key. For the tools, sketch_spots(y) in spots, sketch_spot(id) in on_spot, and
// draw_sketch_tools(y) in draw: two rows of colors, then the brushes and three widths, 0.285 high in all.
// It may write its own sketch_sizes(), sketch_room() (how many letters and things a drawing may take), sketch_keep(at) (keeps
// a place on the paper), sketch_way(at) (which way goo drips from there), and sketch_brushes().

fn new_sketch() { #{ lines: [], all: "", line: [], back: [], brush: "goo", color: 4, size: 1, pen: false, inking: false, cursor: [0.5, 0.5], drips: [], full: false } }
fn sketch_sizes() { [1, 4, 8] }
fn sketch_room() { #{ letters: 5000, things: 5000 } }
fn sketch_keep(at) { [limit(at[0], 0.0, 1.0), limit(at[1], 0.0, 1.0)] }
fn sketch_way(at) { [0.0, 1.0] }
fn sketch_brushes() { [["goo", "Thick goo"], ["drip", "Dripping goo"], ["glow", "Glowing line"], ["beads", "Beads"], ["line", "Flat pen"], ["fill", "Fill a loop"], ["erase", "Eraser"]] }
fn ink_names() { ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "Teal", "Brown", "White", "Gray", "Black"] }

fn sketch_join(lines) { let all = ""; for l in lines { all += (if all == "" { "" } else { " " }) + l; } all }
fn sketch_stroke(points) { stroke(if this.art.brush == "drip" { "goo" } else { this.art.brush }, this.art.color, sketch_sizes()[this.art.size], points) }
// Everything on the paper, with what's being drawn now
fn sketch_all() {
    let all = this.art.all;
    for d in this.art.drips { if d.part > 0.02 { let p = min(d.part, 1.0); let to = [d.at[0] + (d.to[0] - d.at[0]) * p, d.at[1] + (d.to[1] - d.at[1]) * p]; all += " " + stroke("goo", d.color, d.wide, [d.at, to]) + " " + stroke("goo", d.color, d.wide + 1, [to]); } }
    if this.art.line.len() > 0 { all += " " + this.sketch_stroke(this.art.line); }
    all
}
fn sketch_set(lines) { this.art.lines = lines; this.art.all = sketch_join(lines); this.art.back = []; this.art.line = []; this.art.drips = []; this.art.full = false; this.art.inking = false; }
fn sketch_empty() { this.art.lines.len() == 0 }

// Puts strokes on the paper as one step. False when they don't fit any more
fn sketch_add(lines, fresh) {
    let more = sketch_join(lines);
    let room = sketch_room();
    let all = this.art.all + (if this.art.all == "" { "" } else { " " }) + more;
    if all.len() > room.letters || drawing_many(all) > room.things { this.art.full = true; sound("no"); return false; }
    if fresh { this.art.back.push([this.art.lines.len(), ()]); if this.art.back.len() > 80 { this.art.back.remove(0); } }
    for l in lines { this.art.lines.push(l); }
    this.art.all = all;
    true
}
fn sketch_down(at) { this.sketch_dry(); this.art.pen = false; this.art.inking = false; this.art.line = [sketch_keep(at)]; }
fn sketch_move(at) {
    let n = this.art.line.len();
    if n == 0 { return false; }
    let at = sketch_keep(at);
    let last = this.art.line[n - 1];
    if distance(last[0], last[1], at[0], at[1]) > 0.006 && n < 1200 { this.art.line.push(at); }
    true
}
// The finger is lifted: the stroke stays, and wet goo begins to run
fn sketch_up() {
    let points = this.art.line;
    if points.len() == 0 { return false; }
    this.art.line = [];
    if !this.sketch_add([this.sketch_stroke(points)], true) { return false; }
    sound(if this.art.brush == "erase" { "rub" } else { "ink" });
    if this.art.brush == "drip" {
        let size = sketch_sizes()[this.art.size];
        let long = 0.0; for i in 1..points.len() { long += distance(points[i][0], points[i][1], points[i - 1][0], points[i - 1][1]); }
        for i in 0..limit((long * 9.0).to_int() + 1, 1, 5) {
            let at = pick(points); let way = sketch_way(at); let far = 0.05 + random() * 0.05 + size * 0.012;
            this.art.drips.push(#{ at: at, to: sketch_keep([at[0] + way[0] * far, at[1] + way[1] * far]), color: this.art.color, wide: max(size - 1, 0), part: 0.0 - i * 0.15, pace: 0.7 + random() * 0.6 });
        }
    }
    true
}
// Drips that still run stay as they'll end, as part of the stroke they came from
fn sketch_dry() {
    if this.art.drips.len() == 0 { return; }
    let lines = [];
    for d in this.art.drips { lines.push(stroke("goo", d.color, d.wide, [d.at, d.to])); lines.push(stroke("goo", d.color, d.wide + 1, [d.to])); }
    this.art.drips = [];
    this.sketch_add(lines, false);
}
fn sketch_undo() {
    this.art.drips = []; this.art.line = []; this.art.full = false; this.art.inking = false;
    if this.art.back.len() == 0 { return false; }
    let was = this.art.back.pop();
    if was[1] != () { this.art.lines = was[1]; } else { this.art.lines.truncate(was[0]); }
    this.art.all = sketch_join(this.art.lines);
    sound("undo");
    true
}
// A clean paper, which Undo brings back
fn sketch_clean() {
    this.sketch_dry();
    if this.sketch_empty() { return false; }
    let was = this.art.lines;
    this.sketch_set([]);
    this.art.back = [[0, was]];
    sound("rub");
    true
}
// True while something moves by itself
fn sketch_frame(seconds) {
    let busy = false;
    if this.art.drips.len() > 0 {
        busy = true;
        let done = true;
        for i in 0..this.art.drips.len() { this.art.drips[i].part += seconds * this.art.drips[i].pace; if this.art.drips[i].part < 1.0 { done = false; } }
        if done { this.sketch_dry(); }
    }
    if this.art.pen {
        let x = (if held("ArrowRight") { 1.0 } else { 0.0 }) - if held("ArrowLeft") { 1.0 } else { 0.0 };
        let y = (if held("ArrowDown") { 1.0 } else { 0.0 }) - if held("ArrowUp") { 1.0 } else { 0.0 };
        if x != 0.0 || y != 0.0 { this.art.cursor = sketch_keep([this.art.cursor[0] + x * seconds * 0.42, this.art.cursor[1] + y * seconds * 0.42]); if this.art.inking { this.sketch_move(this.art.cursor); } }
        busy = true;
    }
    busy
}
// D takes the pen, the arrow keys move it, Enter begins and ends a line, and U undoes
fn sketch_key(key) {
    if key == "d" { this.sketch_lift(); this.art.pen = !this.art.pen; sound("tap"); return true; }
    if key == "u" { this.sketch_undo(); return true; }
    if !this.art.pen { return false; }
    if key.starts_with("Arrow") { return true; }
    if key == "Enter" || key == " " { if this.art.inking { this.sketch_lift(); } else { let at = this.art.cursor; this.sketch_down(at); this.art.pen = true; this.art.inking = true; } return true; }
    if key == "Escape" { this.sketch_lift(); this.art.pen = false; return true; }
    false
}
fn sketch_lift() { if this.art.inking { this.art.inking = false; this.sketch_up(); } }

fn sketch_spots(y) {
    let all = [];
    for i in 0..12 { all.push(#{ id: "ink" + i, x: 0.03 + (i % 6) * 0.158, y: y + (i / 6) * 0.088, w: 0.15, h: 0.08, label: ink_names()[i] }); }
    let brushes = sketch_brushes(); let step = 0.94 / (brushes.len() + 3);
    for i in 0..brushes.len() { all.push(#{ id: "brush_" + brushes[i][0], x: 0.03 + i * step, y: y + 0.18, w: step - 0.007, h: 0.1, label: brushes[i][1] }); }
    for i in 0..3 { all.push(#{ id: "wide" + i, x: 0.03 + (brushes.len() + i) * step, y: y + 0.18, w: step - 0.007, h: 0.1, label: ["Thin", "Medium", "Thick"][i] }); }
    all
}
fn sketch_spot(id) {
    if id.starts_with("ink") { this.art.color = parse_int(id.sub_string(3)); if this.art.brush == "erase" { this.art.brush = "goo"; } }
    else if id.starts_with("brush_") { this.art.brush = id.sub_string(6); }
    else if id.starts_with("wide") { this.art.size = parse_int(id.sub_string(4)); }
    else { return false; }
    sound("tap");
    true
}
fn draw_sketch_tools(y) {
    let inks = content("inks");
    for s in sketch_spots(y) {
        let mid = s.x + s.w / 2.0; let low = s.y + s.h / 2.0;
        if s.id.starts_with("ink") {
            let i = parse_int(s.id.sub_string(3));
            let on = this.art.color == i && this.art.brush != "erase";
            if on { rect(s.x - 0.007, s.y - 0.007, s.w + 0.014, s.h + 0.014, 0.04, paint("light")); }
            rect(s.x, s.y, s.w, s.h, 0.034, inks[i]);
            if on { sign("check", mid - 0.026, low - 0.026, 0.052, 0.052, if [1, 2, 9, 6].contains(i) { "#2b2340" } else { "#ffffff" }); }
            continue;
        }
        let brush = if s.id.starts_with("brush_") { s.id.sub_string(6) } else { "" };
        let on = if brush == "" { s.id == "wide" + this.art.size } else { brush == this.art.brush };
        rect(s.x, s.y, s.w, s.h, 0.03, if on { paint("star") } else { "#ffffff" });
        let ink = inks[this.art.color]; if this.art.color == 9 { ink = "#c9cfe0"; }
        // (A little of what each brush does, in the color it'll have)
        let wave_line = [[0.14, 0.62], [0.32, 0.36], [0.52, 0.5], [0.68, 0.64], [0.86, 0.38]];
        let size = s.w * 0.94;
        switch brush {
            "" => { let i = parse_int(s.id.sub_string(4)); let w = [0.018, 0.036, 0.058][i]; plain_oval(mid - w / 2.0, low - w / 2.0, w, w, "#2b2340"); }
            "erase" => rect(mid - 0.029, low - 0.019, 0.058, 0.038, 0.01, "#ff7fa6", -25),
            "fill" => drawing(stroke("fill", 0, 0, [[0.16, 0.5], [0.3, 0.2], [0.62, 0.16], [0.86, 0.42], [0.76, 0.78], [0.4, 0.84]]), mid - size / 2.0, low - size / 2.0, size, [ink], "#ffffff"),
            "drip" => drawing(stroke("goo", 0, 9, [[0.16, 0.26], [0.84, 0.26]]) + " " + stroke("goo", 0, 5, [[0.3, 0.3], [0.3, 0.78]]) + " " + stroke("goo", 0, 5, [[0.64, 0.3], [0.64, 0.6]]), mid - size / 2.0, low - size / 2.0, size, [ink], "#ffffff"),
            "beads" => drawing(stroke("beads", 0, 9, [[0.14, 0.66], [0.38, 0.4], [0.62, 0.6], [0.86, 0.34]]), mid - size / 2.0, low - size / 2.0, size, [ink], "#ffffff"),
            _ => { if brush == "glow" { rect(s.x + 0.007, s.y + 0.007, s.w - 0.014, s.h - 0.014, 0.024, "#231c46"); } drawing(stroke(brush, 0, if brush == "line" { 6 } else { 9 }, wave_line), mid - size / 2.0, low - size / 2.0, size, [ink], "#ffffff"); }
        }
    }
}
// Where the pen of somebody with keys is, on a paper at a place so wide
fn draw_sketch_pen(x, y, size) {
    if !this.art.pen { return; }
    let c = this.art.cursor; let w = (0.012 + 0.0125 * sketch_sizes()[this.art.size]) * size + 0.016;
    ring(x + c[0] * size - w / 2.0, y + c[1] * size - w / 2.0, w, w, 0.007, "#ffffff"); ring(x + c[0] * size - w / 2.0 - 0.006, y + c[1] * size - w / 2.0 - 0.006, w + 0.012, w + 0.012, 0.005, if this.art.inking { paint("star") } else { "#2b2340" });
}

/* ---- A drawing as the letters of a link ---- */

fn link_letters() { "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_" }
// Each stroke with how many points it has before it, or "" when a link can't hold them all. `first` begins it, such as for which paper it's on
fn sketch_link(first, lines) {
    let all = first; let letters = link_letters();
    for l in lines { let n = (l.len() - 3) / 3; all += l.sub_string(0, 3) + letters.sub_string(n / 64, 1) + letters.sub_string(n % 64, 1) + l.sub_string(3); if all.len() > 2000 { return ""; } }
    if all.len() == first.len() { "" } else { all }
}
// The strokes of such a link after its first letters, or () when it isn't one. Anybody can write one, so all of it is checked
fn sketch_read(code, first) {
    let lines = []; let at = first; let letters = link_letters();
    while at < code.len() {
        if code.len() < at + 8 { return (); }
        let n = letters.index_of(code.sub_string(at + 3, 1)) * 64 + letters.index_of(code.sub_string(at + 4, 1));
        let l = code.sub_string(at, 3) + code.sub_string(at + 5, n * 3);
        if n < 1 || l.len() != 3 + n * 3 || !is_drawing(l) { return (); }
        lines.push(l); at += 5 + n * 3;
    }
    if lines.len() == 0 || drawing_many(sketch_join(lines)) > sketch_room().things { () } else { lines }
}

/* ---- A gallery of twelve pictures ---- */
// The state has `pictures: []` and `gone: ()`, the last one taken down. The game writes see(one, i), which opens a picture,
// gallery_label(one), its name for a screen reader, and gallery_show(one, x, y, size), which draws it with its frame. It may
// write gallery_empty(x, y, size), a place where one could hang, and gallery_top(), how far down the frames begin.

fn gallery_top() { 0.16 }
fn gallery_box(i) { [0.045 + (i % 3) * 0.31, gallery_top() + (i / 3) * 0.335, 0.29, 0.315] }
fn gallery_empty(x, y, size) { rect(x, y, size, size, 0.03, "#1a123c38"); frame(x + 0.008, y + 0.008, size - 0.016, size - 0.016, 0.024, 0.004, "#ffffff30"); }
// Hangs one up. False, saying why, when it hangs there already or there's no room
fn gallery_hang(one) {
    if this.pictures.contains(one) { this.say_so("This one hangs there already"); sound("no"); return false; }
    if this.pictures.len() >= 12 { this.say_so("The gallery is full. Take one down first"); sound("no"); return false; }
    this.pictures.push(one); sound("keep");
    true
}
fn gallery_down(i) { this.gone = this.pictures[i]; this.pictures.remove(i); sound("bye"); }
fn gallery_spots() {
    let all = [];
    for i in 0..this.pictures.len() { let b = gallery_box(i); all.push(#{ id: "picture" + i, x: b[0], y: b[1], w: b[2], h: b[3], label: "Picture " + (i + 1) + ", " + gallery_label(this.pictures[i]) }); }
    if this.gone != () && this.pictures.len() < 12 { let b = gallery_box(this.pictures.len()); all.push(#{ id: "rehang", x: b[0], y: b[1], w: b[2], h: b[3], label: "Hang the last one up again" }); }
    all
}
fn gallery_spot(id) {
    if id.starts_with("picture") { let i = parse_int(id.sub_string(7)); this.see(this.pictures[i], i); sound("open"); return true; }
    if id == "rehang" && this.gone != () { if this.gallery_hang(this.gone) { this.gone = (); } return true; }
    false
}
fn draw_gallery() {
    for i in 0..12 {
        let b = gallery_box(i); let size = 0.255; let x = b[0] + (b[2] - size) / 2.0; let y = b[1] + 0.012;
        if i < this.pictures.len() { this.gallery_show(this.pictures[i], x, y, size); continue; }
        gallery_empty(x, y, size);
        if i == this.pictures.len() && this.gone != () { text("Hang the last", x + size / 2.0, y + 0.105, 0.036, "light"); text("one again", x + size / 2.0, y + 0.15, 0.036, "light"); }
    }
}
