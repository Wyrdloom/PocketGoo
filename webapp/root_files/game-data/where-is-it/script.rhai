// Where Is It?: put a pin where you think a city is. The map runs from 84 degrees north to 60 south.
// Places on the map are #{ x, y } with x from 0 to 1 and y from 0.2 to 0.6: `pin` is where the pin is, `clue` the middle of a
// circle that has the city in it, and `tried` every pin so far beside where it should have been. `view` says what the window
// shows: the place in its middle and how many times bigger than the whole world, and `to` what it's on its way to.

fn start(puzzle) {
    let list = shuffled(content(if demo() { "demo" } else { "places" }));
    list.truncate(setting("rounds"));
    #{ places: list, round: 0, pin: (), checked: false, points: 0, says: "", clue: (), tried: [] }
}

fn top() { 0.2 }
// Whether there's room beside the view, as in full screen on a phone held sideways. Then the map is as wide as that allows,
// with every button in one row under it.
fn wide() { spare()[0] >= 0.3 }
// The window the map is seen through, from top() down
fn across() { if wide() { min(0.94 + spare()[0] * 2.0, 2.02) } else { 1.0 } }
fn left() { 0.5 - across() / 2.0 }
fn tall() { if wide() { 0.79 } else { 0.66 } }
fn buttons_y() { if wide() { 1.025 } else { 1.02 } }
// How many times bigger than the whole world is in one view width
fn scale() { this.seen().z * across() }
fn whole() { #{ x: 0.5, y: 0.4, z: 1.0 } }
fn closest() { 10.0 }

fn seen() { this.view ?? whole() }
// Where a place on the map is in the window, and back
fn at_x(x) { (x - this.seen().x) * this.scale() + 0.5 }
fn at_y(y) { (y - this.seen().y) * this.scale() + top() + tall() / 2.0 }
fn on_map(x, y) { let v = this.seen(); #{ x: (x - 0.5) / this.scale() + v.x, y: (y - top() - tall() / 2.0) / this.scale() + v.y } }
fn inside(x, y, room) { within(edges(), x, y, room) }
// The window's left, top, right, and bottom, so whoever asks about many places works them out once
fn edges() { let l = left(); let t = top(); [l, t, l + across(), t + tall()] }
fn within(e, x, y, room) { x > e[0] + room && x < e[2] - room && y > e[1] + room && y < e[3] - room }

// A view that never leaves the world: nothing past its sides, and its top and bottom only when it's smaller than the window
fn kept(v) {
    let z = limit(v.z, 1.0, closest());
    let x = 0.5 / z; let y = tall() / 2.0 / z / across();
    #{ x: limit(v.x, x, 1.0 - x), y: if y >= 0.2 { 0.4 } else { limit(v.y, 0.2 + y, 0.6 - y) }, z: z }
}
fn look(v) { if this.view == () { this.view = whole(); } this.to = kept(v); }
fn aim() { this.to ?? this.seen() }
fn zoom(times) {
    let v = this.aim();
    // Closer to the pin, when it's in the window, as that's what is being looked at
    let to = if times > 1.0 && this.pin != () && !this.checked && inside(this.at_x(this.pin.x), this.at_y(this.pin.y), 0.0) { this.pin } else { v };
    this.look(#{ x: to.x, y: to.y, z: v.z * times });
}
fn slide(x, y) { let v = this.aim(); this.look(#{ x: v.x + x * 0.3 / v.z, y: v.y + y * tall() / 3.0 / v.z / across(), z: v.z }); }

fn place() { this.places[this.round] }

fn spot_of(place) { #{ x: (place.lon + 180.0) / 360.0, y: top() + (84.0 - place.lat) / 360.0 } }

fn put(at) { this.pin = #{ x: limit(at.x, 0.0, 1.0), y: limit(at.y, top(), top() + 0.4) }; }

// A tap drops the pin, a finger on the pin drags it, and one anywhere else drags a map that's been zoomed. Two fingers pinch.
fn on_press(x, y) {
    this.hold = ();
    if !inside(x, y, 0.0) { return false; }
    let near = this.pin != () && hypot(this.at_x(this.pin.x) - x, this.at_y(this.pin.y) - 0.03 - y) < 0.075;
    let small = this.aim().z <= 1.01;
    this.hold = #{ how: if near && !this.checked { "pin" } else { "tap" }, x: x, y: y, view: this.seen(), pin: this.pin, was: this.pin };
    // (The whole world has nowhere to be dragged to)
    if small && !near && !this.checked { this.put(this.on_map(x, y)); this.hold.how = "pin"; this.hold.pin = this.pin; }
    true
}

fn on_move(x, y) {
    let h = this.hold;
    if h == () || h.how == "pinch" { return false; }
    let far = [x - h.x, y - h.y];
    if h.how == "tap" {
        if hypot(far[0], far[1]) < 0.02 || this.seen().z <= 1.01 { return false; }
        this.hold.how = "map"; h.how = "map";
    }
    let z = h.view.z;
    far = [far[0] / across(), far[1] / across()];
    if h.how == "pin" { this.put(#{ x: h.pin.x + far[0] / z, y: h.pin.y + far[1] / z }); }
    else { this.view = kept(#{ x: h.view.x - far[0] / z, y: h.view.y - far[1] / z, z: z }); this.to = (); }
    true
}

fn on_release(x, y) {
    let h = this.hold; this.hold = ();
    if h == () || h.how != "tap" || this.checked { return h != (); }
    this.put(this.on_map(x, y));
    true
}

// Two fingers: what was under them stays under them
fn pinch() {
    let all = fingers();
    if all.len() < 2 {
        if this.hold != () && this.hold.how == "pinch" { if all.len() == 0 { this.hold = (); } return all.len() > 0; }
        return false;
    }
    let a = all[0]; let b = all[1];
    let far = max(hypot(a.x - b.x, a.y - b.y), 0.03); let mid = [(a.x + b.x) / 2.0, (a.y + b.y) / 2.0];
    if this.hold == () || this.hold.how != "pinch" {
        // (The first of them may have moved the pin before the second came)
        if this.hold != () && !this.checked { this.pin = this.hold.was; }
        this.hold = #{ how: "pinch", far: far, z: this.seen().z, at: this.on_map(mid[0], mid[1]) };
    }
    let z = limit(this.hold.z * far / this.hold.far, 1.0, closest());
    this.view = kept(#{ x: this.hold.at.x - (mid[0] - 0.5) / z / across(), y: this.hold.at.y - (mid[1] - top() - tall() / 2.0) / z / across(), z: z });
    this.to = ();
    true
}

// On its way to where it was told to look
fn view_moves(seconds) {
    let to = this.to; if to == () { return false; }
    let v = this.view; let k = 1.0 - exp(-seconds * 9.0);
    if abs(to.z / v.z - 1.0) < 0.004 && hypot(to.x - v.x, to.y - v.y) * v.z < 0.001 { this.view = to; this.to = (); return true; }
    this.view = kept(#{ x: v.x + (to.x - v.x) * k, y: v.y + (to.y - v.y) * k, z: v.z * (to.z / v.z) ** k });
    true
}

fn spots() {
    if demo() { return []; }
    let all = [];
    let names = [["out", "Zoom out"], ["in", "Zoom in"], ["left", "Move the map left"], ["up", "Move the map up"], ["down", "Move the map down"], ["right", "Move the map right"], ["whole", "See the whole world"]];
    for i in 0..7 { all.push(#{ id: names[i][0], x: if wide() { left() } else { 0.02 } + i * 0.1385, y: if wide() { buttons_y() } else { 0.892 }, w: 0.129, h: 0.115, label: names[i][1] }); }
    all
}

fn on_spot(id) {
    switch id {
        "in" => this.zoom(1.7), "out" => this.zoom(1.0 / 1.7), "whole" => this.look(whole()),
        "left" => this.slide(-1, 0), "right" => this.slide(1, 0), "up" => this.slide(0, -1), "down" => this.slide(0, 1),
        _ => { return false; }
    }
    sound("tap");
    "keep"
}

fn on_key(key) {
    if key == "+" || key == "=" { return this.on_spot("in"); }
    if key == "-" { return this.on_spot("out"); }
    if key == "0" { return this.on_spot("whole"); }
    let way = switch key { "ArrowUp" => [0, -1], "ArrowDown" => [0, 1], "ArrowLeft" => [-1, 0], "ArrowRight" => [1, 0], _ => () };
    if way == () || this.checked { return false; }
    let v = this.aim();
    if this.pin == () { this.put(v); }
    this.put(#{ x: this.pin.x + way[0] * 0.01 / v.z, y: this.pin.y + way[1] * 0.01 / v.z });
    // (The map follows it)
    let room = [0.5 / v.z * 0.8, tall() / 2.0 / v.z / across() * 0.8];
    if v.z > 1.01 { this.look(#{ x: limit(v.x, this.pin.x - room[0], this.pin.x + room[0]), y: limit(v.y, this.pin.y - room[1], this.pin.y + room[1]), z: v.z }); }
    true
}

// Kilometers over the Earth's surface.
fn how_far() {
    let turn = 0.017453292519943295;
    let place = this.place();
    let a = place.lat * turn;
    let b = (84.0 - (this.pin.y - top()) * 360.0) * turn;
    let across = (this.pin.x * 360.0 - 180.0 - place.lon) * turn;
    let h = sin((a - b) / 2) ** 2.0 + cos(a) * cos(b) * sin(across / 2) ** 2.0;
    (12742.0 * asin(sqrt(min(h, 1.0)))).to_int()
}

fn on_button(id) {
    if id == "clue" {
        // The city is somewhere in it, but not in the middle
        let at = spot_of(this.place()); let a = random() * 6.28; let off = 0.015 + random() * 0.05;
        this.clue = #{ x: at.x + cos(a) * off, y: limit(at.y + sin(a) * off, top() + 0.05, top() + 0.35) };
        sound("clue");
        if this.aim().z > 1.01 { this.look(#{ x: this.clue.x, y: this.clue.y, z: min(this.aim().z, 4.0) }); }
        return "keep";
    }
    if id == "check" {
        let far = this.how_far();
        // Full marks within 250 km, and none past 5,000.
        let points = limit(((5000 - far) / 4.75).to_int(), 0, 1000);
        // (A clue halves them)
        if this.clue != () { points /= 2; }
        this.points += points;
        this.checked = true;
        this.says = (if far <= 250 { "Right on it! " } else if far <= 1000 { "So close! " } else if far <= 2500 { "The right part of the world. " } else { "" }) + far + " km away. " + counted(points, "point") + ".";
        let at = spot_of(this.place());
        if this.tried == () { this.tried = []; }
        this.tried.push([this.pin.x, this.pin.y, at.x, at.y]);
        // Both the pin and the city, as near as they fit
        let apart = max(abs(at.x - this.pin.x) / 0.7, abs(at.y - this.pin.y) * across() / (tall() - 0.3));
        this.look(#{ x: (at.x + this.pin.x) / 2.0, y: (at.y + this.pin.y) / 2.0, z: min(this.aim().z, 1.0 / max(apart, 0.1)) });
        let v = this.to; let x = (at.x - v.x) * v.z * across() + 0.5; let y = (at.y - v.y) * v.z * across() + top() + tall() / 2.0;
        rise("+" + points, x, y, 0.09, "ink");
        if points > 500 { burst(x, y, "good", if far <= 250 { 40 } else { 24 }); }
        sound(if points > 500 { "right" } else { "wrong" });
    } else {
        this.round += 1;
        this.pin = (); this.clue = ();
        this.checked = false;
        this.look(whole());
        this.says = "";
    }
    true
}

// The demo: it looks closer, drags the pin to the city, checks it, and takes one clue a game
fn on_frame(seconds) {
    if !demo() {
        let pinched = this.pinch();
        return this.view_moves(seconds) || pinched || fingers().len() > 0;
    }
    this.view_moves(seconds);
    if !(this.demoing ?? false) { this.demo_new(); return true; }
    if this.demo_aim == "drag" {
        // Slowing as it gets there
        this.demo_t = min(this.demo_t + seconds / 1.3, 1.0);
        let k = 1.0 - (1.0 - this.demo_t) ** 2.0;
        let a = this.demo_from; let b = this.demo_to;
        this.put(#{ x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k });
        if this.demo_t >= 1.0 { this.demo_aim = "check"; this.demo_wait = 0.9; }
        return true;
    }
    this.demo_wait -= seconds;
    if this.demo_wait > 0.0 { return true; }
    let last = this.round + 1 >= this.places.len();
    if this.demo_aim == "check" { this.demo_aim = ""; this.on_button("check"); this.demo_wait = 3.0; }
    else if this.demo_aim == "clue" { this.demo_aim = ""; this.on_button("clue"); this.demo_wait = 1.2; }
    else if this.demo_aim == "next" { this.demo_aim = ""; this.on_button("next"); this.demo_wait = 1.0; }
    else if this.demo_aim == "end" { this.demo_new(); }
    else if this.checked {
        if last {
            this.demo_aim = "end"; this.demo_wait = 4.5; this.look(whole());
            fireworks(["good", "pin", "land", "host"], 0.3); sound("right");
        } else { this.demo_aim = "next"; this.demo_wait = 0.5; }
    } else if this.round == 2 && this.clue == () { this.demo_aim = "clue"; this.demo_wait = 0.8; }
    else {
        // Close, as somebody who knows the map would be: well within what scores full marks
        let at = spot_of(this.place());
        this.demo_to = #{ x: limit(at.x + random() * 0.005 - 0.0025, 0.0, 1.0), y: limit(at.y + random() * 0.005 - 0.0025, top(), top() + 0.4) };
        this.demo_from = if this.clue != () { this.clue } else { #{ x: 0.5, y: top() + 0.2 } };
        this.demo_t = 0.0; this.demo_aim = "drag";
        this.look(#{ x: at.x, y: at.y, z: 3.0 });
    }
    true
}

// A new game for the demo, from the start, wherever the last one had got to
fn demo_new() {
    let fresh = start(());
    for k in fresh.keys() { this[k] = fresh[k]; }
    this.demoing = true; this.demo_aim = ""; this.demo_wait = 1.0; this.look(whole());
}

// The button the demo is about to press, ringed, and how the game went
fn demo_marks() {
    if !demo() { return; }
    switch this.demo_aim ?? "" {
        "check" | "next" | "clue" => { let b = button_place(this.demo_aim); frame(b.x - 0.01, b.y - 0.01, b.w + 0.02, b.h + 0.02, 0.05, 0.01, "ink"); }
        "end" => {
            rect(0.17, 1.03, 0.66, 0.1, 0.045, "shade");
            text("" + this.points + " of " + this.places.len() * 1000 + " points", 0.5, 1.082, 0.044, "#ffffff");
        }
        _ => (),
    }
}

fn shows(id) {
    let there = if id == "clue" { this.clue == () && !this.checked } else if id == "check" { this.pin != () && !this.checked } else { this.checked && this.round + 1 < this.places.len() };
    if there { button_place(id) } else { false }
}
fn button_place(id) {
    let w = if id == "clue" { 0.2 } else { 0.32 }; let right = left() + across();
    if wide() { #{ x: if id == "clue" { right - 0.54 } else { right - w }, y: buttons_y(), w: w, h: 0.115 } }
    else if id == "clue" { #{ x: 0.03, y: buttons_y(), w: 0.24, h: 0.12 } } else { #{ x: 0.3, y: buttons_y(), w: 0.4, h: 0.12 } }
}

fn score() { this.points }

fn finished() {
    if demo() { return false; }
    if !this.checked || this.round + 1 < this.places.len() { return false; }
    #{ won: true, text: this.says + " You scored " + this.points + " of " + this.places.len() * 1000 + "." }
}

fn status() { if this.says != "" { this.says } else { "Place " + (this.round + 1) + " of " + this.places.len() } }

// The goo that asks, dressed for a long trip. It looks at your pin, and minds how close you were
fn host(x, y, s) {
    let look = if this.pin == () { [-0.3, 0.5] } else { [limit((this.pin.x - x) * 1.6, -1.0, 1.0), 0.8] };
    let mood = if !this.checked { "" } else if this.near() { "joy" } else { "surprised" };
    goo(#{ name: "host", x: x, y: y, size: s, color: "host", mood: mood, look_x: look[0], look_y: look[1], loose: 0.5 });
    oval(x + s * 0.2, y - s * 0.16, s * 0.6, s * 0.46, "hat");
    rect(x + s * 0.2, y + s * 0.03, s * 0.6, s * 0.07, s * 0.02, "rim");
    rect(x + s * 0.03, y + s * 0.09, s * 0.94, s * 0.085, s * 0.04, "hat");
}

fn near() { this.how_far() < 2600 }

fn draw() {
    let many = this.places.len();
    this.host(0.835, 0.045, 0.135);
    sign("arrow", 0.79, 0.075, 0.055, 0.06, "paper");
    rect(0.02, 0.022, 0.79, 0.16, 0.045, "paper");
    text_box("Where is " + this.place().name + "?", 0.045, 0.025, 0.74, 0.115, 0.062, "ink");
    // Which place this is
    for i in 0..many { plain_oval(0.415 + (i - (many - 1) / 2.0) * 0.036 - 0.009, 0.146, 0.018, 0.018, if i < this.round || (i == this.round && this.checked) { "done" } else if i == this.round { "tool" } else { "todo" }); }

    // (Where a place on the map is in the window, as at_x and at_y say, but the window and the view are worked out only once)
    let v = this.seen(); let z = v.z; let wide = wide(); let w = across(); let big = z * w; let e = edges(); let l = e[0]; let t = e[1]; let right = e[2]; let bottom = e[3]; let h = tall(); let half = h / 2.0;
    let from = ((0.0 - v.x) * big + 0.5); let up = ((0.2 - v.y) * big + t + half);
    let window = [l, t, w, h];
    tray(l, t, w, h, "sea", "rim");
    // Lines every 30 degrees, as on a paper map
    for i in 1..12 { let x = ((i / 12.0 - v.x) * big + 0.5); if x > l && x < right { plain_rect(x - 0.0007, t, 0.0014, h, "grid"); } }
    for lat in [60, 30, 0, -30] { let y = ((0.2 + (84 - lat) / 360.0 - v.y) * big + t + half); if y > t && y < bottom { plain_rect(l, y - 0.0007, w, if lat == 0 { 0.0026 } else { 0.0014 }, "grid"); } }
    // Little waves, and a boat that never gets anywhere
    for at in [[0.13, 0.36], [0.4, 0.29], [0.385, 0.45], [0.7, 0.47], [0.94, 0.33], [0.07, 0.5], [0.22, 0.52], [0.58, 0.55]] {
        let x = ((at[0] - v.x) * big + 0.5) + 0.004 * wave(0.9, at[0] * 20.0); let y = ((at[1] - v.y) * big + t + half);
        if !within(e, x + 0.016, y, 0.03) { continue; }
        for k in 0..2 { line(x + k * 0.016, y, x + 0.008 + k * 0.016, y - 0.005, 0.0022, "wave"); line(x + 0.008 + k * 0.016, y - 0.005, x + 0.016 + k * 0.016, y, 0.0022, "wave"); }
    }
    // (The land's own thickness under it, from a plainer outline while it's small, since only its edge shows)
    picture_within(if z < 1.5 { "coast" } else { "world" }, [from, up + 0.0045, big, 0.4 * big], "cliff", window);
    picture_within("world", [from, up, big, 0.4 * big], "land", window);
    picture_within("lakes", [from, up, big, 0.4 * big], "sea", window);
    // A compass in the empty sea
    let c = [((0.083 - v.x) * big + 0.5), ((0.553 - v.y) * big + t + half)];
    if within(e, c[0], c[1], 0.035) {
        plain_oval(c[0] - 0.028, c[1] - 0.028, 0.056, 0.056, "#ffffff70");
        for i in 0..4 { sign("petal", c[0] - 0.006, c[1] + if i == 0 { -0.026 } else { -0.012 }, 0.012, 0.026, if i == 0 { "pin" } else { "rim" }, i * 90); }
    }
    let b = [((0.045 - v.x) * big + 0.5) - 0.015 + 0.008 * wave(0.25, 0.0), ((0.44 - v.y) * big + t + half) + 0.0025 * wave(1.4, 0.0)];
    if within(e, b[0] + 0.015, b[1], 0.035) {
        triangle(b[0] + 0.004, b[1] - 0.026, 0.02, 0.024, "#ffffff");
        rect(b[0], b[1], 0.03, 0.009, 0.004, "rim");
    }
    // Clouds that drift over, thin enough to see the land through, until somebody looks closer
    let thin = ((2.0 - z) * 72.0).to_int();
    if thin > 15 { for c in [[0.2, 0.225, 0.11], [0.62, 0.41, 0.09], [0.8, 0.235, 0.12]] { plain_sign("cloud", ((c[0] - v.x) * big + 0.5) + 0.05 * wave(0.12, c[0] * 9.0), ((c[1] - v.y) * big + t + half), c[2], c[2] * 0.42, "#ffffff" + thin.to_hex()); } }

    // Every pin of the game at the end, each on its way to its city
    if (this.finished() != false || (demo() && this.demo_aim == "end")) && this.tried != () {
        for way in this.tried {
            let p = [((way[0] - v.x) * big + 0.5), ((way[1] - v.y) * big + t + half), ((way[2] - v.x) * big + 0.5), ((way[3] - v.y) * big + t + half)];
            if !within(e, p[0], p[1], 0.0) || !within(e, p[2], p[3], 0.0) { continue; }
            line(p[0], p[1], p[2], p[3], 0.003, "ink"); plain_oval(p[0] - 0.007, p[1] - 0.007, 0.014, 0.014, "pin"); sign("star", p[2] - 0.015, p[3] - 0.016, 0.03, 0.03, "good");
        }
    }
    if this.clue != () && !this.checked {
        // (Dots around it, as a circle bigger than the window would lie over everything else)
        let r = (0.075 + 0.002 * wave(1.6, 0.0)) * big; let m = [((this.clue.x - v.x) * big + 0.5), ((this.clue.y - v.y) * big + t + half)];
        if within(e, m[0], m[1], r) { plain_oval(m[0] - r, m[1] - r, r * 2.0, r * 2.0, "#ffd97a50"); }
        let many = max((r * 60.0).to_int(), 24);
        for i in 0..many { let a = i * 6.2832 / many; let x = m[0] + cos(a) * r; let y = m[1] + sin(a) * r; if within(e, x, y, 0.006) { plain_oval(x - 0.005, y - 0.005, 0.01, 0.01, "host"); } }
    }
    if this.checked {
        let place = spot_of(this.place()); let at = #{ x: ((place.x - v.x) * big + 0.5), y: ((place.y - v.y) * big + t + half) }; let pin = #{ x: ((this.pin.x - v.x) * big + 0.5), y: ((this.pin.y - v.y) * big + t + half) };
        // A dotted way from the pin to the city
        let far = hypot(at.x - pin.x, at.y - pin.y);
        let dots = min((far / 0.018).to_int(), 80);
        for i in 1..dots { let k = i / (dots * 1.0); let x = pin.x + (at.x - pin.x) * k; let y = pin.y + (at.y - pin.y) * k; if within(e, x, y, 0.004) { plain_oval(x - 0.0035, y - 0.0035, 0.007, 0.007, "ink"); } }
        if within(e, at.x, at.y, 0.0) {
            let r = 0.022 + 0.005 * wave(3.0, 0.0);
            ring(at.x - r, at.y - r, r * 2.0, r * 2.0, 0.005, "pin");
            sign("star", at.x - 0.02, at.y - 0.021, 0.04, 0.04, "good");
        }
        // How far it was, where there's room for it
        let w = 0.21;
        let x = limit((at.x + pin.x) / 2.0 - w / 2.0, l + 0.02, right - 0.02 - w);
        let y = if max(at.y, pin.y) < bottom - 0.13 { max(at.y, pin.y) + 0.035 } else { min(at.y, pin.y) - 0.15 };
        y = limit(y, t + 0.015, bottom - 0.07);
        rect(x, y, w, 0.056, 0.026, "shade");
        text("" + this.how_far() + " km", x + w / 2.0, y + 0.03, 0.036, "#ffffff");
    }
    if this.pin != () {
        let p = [((this.pin.x - v.x) * big + 0.5), ((this.pin.y - v.y) * big + t + half)];
        if within(e, p[0], p[1], 0.0) {
            plain_oval(p[0] - 0.013, p[1] - 0.005, 0.026, 0.01, "#00000050");
            picture("pin", p[0] - 0.03, p[1] - 0.078 - 0.05 * changed("pin", "" + this.pin.x + this.pin.y), 0.06, 0.08, "pin");
        }
    } else if wide { let b = button_place("check"); rect(b.x, b.y + 0.012, b.w, 0.09, 0.04, "shade"); text(if demo() { "Dropping the pin" } else { "Tap the map" }, b.x + b.w / 2.0, b.y + 0.058, 0.034, "#ffffff"); }
    else { rect(0.3, 1.035, 0.55, 0.09, 0.04, "shade"); text(if demo() { "Dropping the pin" } else { "Tap the map to drop your pin" }, 0.575, 1.082, 0.034, "#ffffff"); }
    this.draw_ways();
    this.demo_marks();
}

// The buttons that look closer and move the map
fn draw_ways() {
    let v = this.aim();
    for s in this.spots() {
        let can = switch s.id { "in" => v.z < closest() - 0.01, "out" | "whole" | "left" | "right" | "up" | "down" => v.z > 1.01, _ => true };
        rect(s.x, s.y, s.w, s.h, 0.035, if can { "paper" } else { "#ffffff80" });
        let x = s.x + s.w / 2.0; let y = s.y + s.h / 2.0; let ink = if can { "tool" } else { "todo" };
        switch s.id {
            "in" | "out" => { plain_rect(x - 0.025, y - 0.005, 0.05, 0.01, ink); if s.id == "in" { plain_rect(x - 0.005, y - 0.025, 0.01, 0.05, ink); } }
            "whole" => { ring(x - 0.028, y - 0.028, 0.056, 0.056, 0.006, ink); plain_rect(x - 0.026, y - 0.003, 0.052, 0.006, ink); ring(x - 0.014, y - 0.028, 0.028, 0.056, 0.005, ink); }
            _ => sign("arrow", x - 0.028, y - 0.028, 0.056, 0.056, ink, switch s.id { "right" => 0, "down" => 90, "left" => 180, _ => 270 }),
        }
    }
}
