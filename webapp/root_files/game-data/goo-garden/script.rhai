// Goo Garden: mix two colors of goo to grow a plant. Every mix grows its own, and new colors come as you find more.
// `found` is the plants grown so far, by their place in the content.

fn start(puzzle) { #{ found: [], first: -1, plant: (), grown: 0.0, fresh: false, says: "" } }

fn names() { ["Red", "Yellow", "Blue", "Green", "Purple", "White"] }

// How many colors are open: three to begin with.
fn colors_open() {
    let count = this.found.len();
    if count >= 13 { 6 } else if count >= 9 { 5 } else if count >= 5 { 4 } else { 3 }
}

// Every pair of colors has its own number, whichever comes first.
fn pair_number(a, b) { let low = min(a, b); let high = max(a, b); high * (high + 1) / 2 + low }

fn spots() {
    let list = [];
    for i in 0..this.colors_open() { list.push(#{ id: "c" + i, x: 0.02 + i * 0.16, y: 0.82, w: 0.155, h: 0.17, label: names()[i] + " goo" + (if this.first == i { ", chosen" } else { "" }) }); }
    for i in this.found { let b = shelf(i); list.push(#{ id: "p" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: content("plants")[i] }); }
    list
}

fn shelf(i) { #{ x: 0.02 + (i % 7) * 0.138, y: 1.03 + (i / 7) * 0.16, w: 0.132, h: 0.15 } }

// The two colors that grow a plant.
fn mix_of(plant) { let high = 0; while (high + 1) * (high + 2) / 2 <= plant { high += 1; } [plant - high * (high + 1) / 2, high] }

fn on_spot(id) {
    let i = parse_int(id.sub_string(1));
    if id.starts_with("p") {
        this.plant = i;
        this.grown = 0.6;
        this.fresh = false;
        let mix = mix_of(i);
        this.says = content("plants")[i] + ": " + names()[mix[0]].to_lower() + " and " + names()[mix[1]].to_lower();
        return true;
    }
    if this.first < 0 {
        this.first = i;
        this.says = names()[i] + " and...";
        sound("pick");
        return true;
    }
    let plant = pair_number(this.first, i);
    this.first = -1;
    this.plant = plant;
    this.grown = 0.0;
    this.fresh = !this.found.contains(plant);
    let open = this.colors_open();
    if this.fresh { this.found.push(plant); }
    this.says = (if this.fresh { "New! " } else { "" }) + content("plants")[plant] + (if this.colors_open() > open { ". You found " + names()[open].to_lower() + " goo too!" } else { "" });
    if this.fresh { for i in 0..6 { burst(0.5, 0.35, "goo" + (i + 1), 7); } }
    sound(if this.fresh { "new" } else { "grow" });
    true
}

fn on_frame(seconds) {
    if this.plant == () || this.grown >= 1.0 { return false; }
    this.grown = min(this.grown + seconds * 0.7, 1.0);
    true
}

fn finished() { this.found.len() == 21 && this.grown >= 1.0 }

fn status() { if this.says != "" { this.says } else { "Choose two colors of goo to mix" } }

fn score() { this.found.len() }

// A flower around its middle. Its first color is the petals and its second the heart, and the pair picks its form.
fn flower(plant, x, y, size) {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    let mix = mix_of(plant);
    let petals = 4 + plant % 5;
    let long = 0.3 + (plant % 3) * 0.06;
    for i in 0..petals {
        let turn = i * 360.0 / petals;
        let a = turn * 0.0174533;
        let px = x + sin(a) * size * long * 0.75;
        let py = y - cos(a) * size * long * 0.75;
        picture(["petal", "bud", "ray"][plant % 3], px - size * 0.17, py - size * long * 0.6, size * 0.34, size * long * 1.2, colors[mix[0]], turn);
    }
    let heart = size * (0.26 + (plant % 2) * 0.08);
    oval(x - heart / 2, y - heart / 2, heart, heart, if mix[0] == mix[1] { "ink" } else { colors[mix[1]] });
}

fn draw() {
    rect(0.0, 0.808, 1.0, 0.71, 0.04, "paper");
    rect(0.17, 0.76, 0.66, 0.05, 0.02, "wood");
    rect(0.37, 0.64, 0.26, 0.13, 0.03, "pot");
    oval(0.375, 0.585, 0.25, 0.06, "soil");
    // Nothing planted yet: a sprout that nods while it waits
    if this.plant == () {
        let nod = 7 * wave(1.2, 0.0);
        line(0.5, 0.6, 0.5 + nod * 0.0006, 0.55, 0.01, "stem");
        sign("leaf", 0.505, 0.5, 0.04, 0.065, "stem", 58 + nod);
        sign("leaf", 0.455, 0.5, 0.04, 0.065, "stem", -58 + nod);
    }
    rect(0.35, 0.61, 0.3, 0.05, 0.02, "pot");
    // The gardener, and a can to water with
    goo(#{ name: "gardener", x: 0.185, y: 0.615, size: 0.15, color: "gardener", mood: if this.fresh { "joy" } else { "" } });
    ring(0.665, 0.655, 0.07, 0.08, 0.012, "can2");
    line(0.76, 0.735, 0.815, 0.675, 0.02, "can2");
    rect(0.69, 0.665, 0.09, 0.1, 0.018, "can");
    oval(0.795, 0.655, 0.04, 0.03, "can");
    if this.plant != () {
        let up = min(this.grown * 1.6, 1.0);
        let top = 0.61 - 0.34 * up;
        line(0.5, 0.61, 0.5, top, 0.018, "stem");
        if up > 0.5 { let sway = 5 * wave(1.1, 0.0); sign("leaf", 0.5 + 0.01, 0.42, 0.08 * up, 0.13 * up, "stem", 62 + sway); sign("leaf", 0.49 - 0.08 * up, 0.47, 0.08 * up, 0.13 * up, "stem", -62 + sway); }
        let open = limit((this.grown - 0.45) / 0.55, 0.0, 1.0);
        if open > 0.0 { flower(this.plant, 0.5, top, 0.42 * open); }
    }
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    for i in 0..6 {
        let x = 0.02 + i * 0.16;
        if i < this.colors_open() { goo(#{ name: "c" + i, x: x + 0.008, y: 0.835 - 0.012 * glide("up" + i, if this.first == i { 1.0 } else { 0.0 }), w: 0.138, h: 0.135, color: colors[i], mood: if this.first == i || this.fresh { "joy" } else { "" } }); if this.first == i { ring(x + 0.002, 0.825, 0.15, 0.155, 0.01, "ink"); } } else { ring(x + 0.03, 0.855, 0.095, 0.095, 0.006, "faint"); text("?", x + 0.077, 0.904, 0.06, "faint"); }
    }
    for i in 0..21 {
        let b = shelf(i);
        dent(b.x, b.y, b.w, b.h, 0.015, "slot");
        if this.found.contains(i) { flower(i, b.x + b.w / 2, b.y + b.h / 2, 0.13 * grow("plant" + i)); } else { text("?", b.x + b.w / 2, b.y + b.h / 2, 0.06, "faint"); }
    }
}
