// Where Is It?: put a pin where you think a city is. The map runs from 84 degrees north to 60 south.
// `pin` is where the pin is, as #{ x, y } in the view.

fn start(puzzle) {
    let list = shuffled(content("places"));
    list.truncate(setting("rounds"));
    // Each row of the map's drawing, as stretches of land.
    let land = [];
    let rows = content("land")[0].rows;
    for row in 0..rows.len() {
        let from = -1;
        let col = 0;
        for ch in rows[row].split("") {
            if ch == "" { continue; }
            if ch == "#" && from < 0 { from = col; }
            if ch != "#" && from >= 0 { land.push([row, from, col - from]); from = -1; }
            col += 1;
        }
        if from >= 0 { land.push([row, from, col - from]); }
    }
    #{ places: list, land: land, across: rows[0].len(), round: 0, pin: (), checked: false, points: 0, says: "" }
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

fn draw() {
    text_box(this.place().name, 0.03, 0.03, 0.94, 0.14, 0.075, "ink");
    plain_rect(0.0, top(), 1.0, 0.4, "sea");
    let size = 1.0 / this.across;
    for part in this.land { plain_rect(part[1] * size, top() + part[0] * size, part[2] * size, size * 1.05, "land"); }
    if this.checked {
        let at = spot_of(this.place());
        line(this.pin.x, this.pin.y, at.x, at.y, 0.004, "ink");
        plain_oval(at.x - 0.016, at.y - 0.016, 0.032, 0.032, "ink");
        plain_oval(at.x - 0.011, at.y - 0.011, 0.022, 0.022, "good");
    }
    if this.pin != () { picture("pin", this.pin.x - 0.03, this.pin.y - 0.078 - 0.05 * changed("pin", "" + this.pin.x + this.pin.y), 0.06, 0.08, "pin"); }
}
