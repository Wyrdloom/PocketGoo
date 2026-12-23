// Where Is It?: put a pin where you think a city is. The map runs from 84 degrees north to 60 south.
// `pin` is where the pin is, as #{ x, y } in the view.

fn start(puzzle) {
    let list = shuffled(content("places"));
    list.truncate(setting("rounds"));
    #{ places: list, round: 0, pin: (), checked: false, points: 0, says: "" }
}

fn top() { 0.2 }

fn place() { this.places[this.round] }

fn spot_of(place) { #{ x: (place.lon + 180.0) / 360.0, y: top() + (84.0 - place.lat) / 360.0 } }

fn on_press(x, y) {
    if this.checked || y < top() || y > top() + 0.4 { return false; }
    this.pin = #{ x: x, y: y };
    true
}

fn on_move(x, y) { this.on_press(x, y) }

fn on_key(key) {
    let way = switch key { "ArrowUp" => [0, -1], "ArrowDown" => [0, 1], "ArrowLeft" => [-1, 0], "ArrowRight" => [1, 0], _ => () };
    if way == () || this.checked { return false; }
    if this.pin == () { this.pin = #{ x: 0.5, y: top() + 0.2 }; }
    this.pin.x = limit(this.pin.x + way[0] * 0.01, 0.0, 1.0);
    this.pin.y = limit(this.pin.y + way[1] * 0.01, top(), top() + 0.4);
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
    if id == "check" {
        let far = this.how_far();
        // Full marks within 250 km, and none past 5,000.
        let points = limit(((5000 - far) / 4.75).to_int(), 0, 1000);
        this.points += points;
        this.checked = true;
        this.says = "" + far + " km away. " + points + " points.";
        let at = spot_of(this.place());
        rise("+" + points, at.x, at.y, 0.09, "ink");
        if points > 500 { burst(at.x, at.y, "good", 24); }
        sound(if points > 500 { "right" } else { "wrong" });
    } else {
        this.round += 1;
        this.pin = ();
        this.checked = false;
        this.says = "";
    }
    true
}

fn shows(id) { if id == "check" { this.pin != () && !this.checked } else { this.checked && this.round + 1 < this.places.len() } }

fn score() { this.points }

fn finished() {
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

    tray(0.0, top(), 1.0, 0.4, "sea", "rim");
    // Lines every 30 degrees, as on a paper map
    for i in 1..12 { plain_rect(i / 12.0 - 0.0007, top(), 0.0014, 0.4, "grid"); }
    for lat in [60, 30, 0, -30] { plain_rect(0.0, top() + (84 - lat) / 360.0 - 0.0007, 1.0, if lat == 0 { 0.0026 } else { 0.0014 }, "grid"); }
    // Little waves, and a boat that never gets anywhere
    for w in [[0.13, 0.36], [0.4, 0.29], [0.385, 0.45], [0.7, 0.47], [0.94, 0.33], [0.07, 0.5], [0.22, 0.52], [0.58, 0.55]] {
        let x = w[0] + 0.004 * wave(0.9, w[0] * 20.0);
        for k in 0..2 { line(x + k * 0.016, w[1], x + 0.008 + k * 0.016, w[1] - 0.005, 0.0022, "wave"); line(x + 0.008 + k * 0.016, w[1] - 0.005, x + 0.016 + k * 0.016, w[1], 0.0022, "wave"); }
    }
    // (The land's own thickness under it)
    picture("world", 0.0, top() + 0.0045, 1.0, 0.4, "cliff");
    picture("world", 0.0, top(), 1.0, 0.4, "land");
    picture("lakes", 0.0, top(), 1.0, 0.4, "sea");
    // A compass in the empty sea
    plain_oval(0.055, 0.525, 0.056, 0.056, "#ffffff70");
    for i in 0..4 { sign("petal", 0.077, if i == 0 { 0.527 } else { 0.541 }, 0.012, 0.026, if i == 0 { "pin" } else { "rim" }, i * 90); }
    let b = [0.03 + 0.008 * wave(0.25, 0.0), 0.44 + 0.0025 * wave(1.4, 0.0)];
    triangle(b[0] + 0.004, b[1] - 0.026, 0.02, 0.024, "#ffffff");
    rect(b[0], b[1], 0.03, 0.009, 0.004, "rim");
    // Clouds that drift over, thin enough to see the land through
    for c in [[0.2, 0.225, 0.11], [0.62, 0.41, 0.09], [0.8, 0.235, 0.12]] { plain_sign("cloud", c[0] + 0.05 * wave(0.12, c[0] * 9.0), c[1], c[2], c[2] * 0.42, "#ffffff48"); }

    if this.checked {
        let at = spot_of(this.place());
        // A dotted way from the pin to the city
        let far = hypot(at.x - this.pin.x, at.y - this.pin.y);
        let dots = (far / 0.018).to_int();
        for i in 1..dots { let k = i / (dots * 1.0); plain_oval(this.pin.x + (at.x - this.pin.x) * k - 0.0035, this.pin.y + (at.y - this.pin.y) * k - 0.0035, 0.007, 0.007, "ink"); }
        let r = 0.022 + 0.005 * wave(3.0, 0.0);
        ring(at.x - r, at.y - r, r * 2.0, r * 2.0, 0.005, "pin");
        sign("star", at.x - 0.02, at.y - 0.021, 0.04, 0.04, "good");
        // How far it was, where there's room for it
        let w = 0.21;
        let x = limit((at.x + this.pin.x) / 2.0 - w / 2.0, 0.02, 0.98 - w);
        let y = if max(at.y, this.pin.y) < 0.5 { max(at.y, this.pin.y) + 0.035 } else { min(at.y, this.pin.y) - 0.15 };
        y = max(y, top() + 0.015);
        rect(x, y, w, 0.056, 0.026, "shade");
        text("" + this.how_far() + " km", x + w / 2.0, y + 0.03, 0.036, "#ffffff");
    }
    if this.pin != () {
        plain_oval(this.pin.x - 0.013, this.pin.y - 0.005, 0.026, 0.01, "#00000050");
        picture("pin", this.pin.x - 0.03, this.pin.y - 0.078 - 0.05 * changed("pin", "" + this.pin.x + this.pin.y), 0.06, 0.08, "pin");
    } else { rect(0.25, 0.655, 0.5, 0.075, 0.037, "shade"); text("Tap the map to drop your pin", 0.5, 0.695, 0.031, "#ffffff"); }
}
