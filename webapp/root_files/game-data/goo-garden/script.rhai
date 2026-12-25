// Goo Garden: mix two colors of goo to grow a plant. Every mix grows its own, and new colors come as you find more.
// `found` is the plants grown so far, by their place in the content: 21 by day, and from 21 on the same mixes by moonlight.
// `wish` is what the visitor would like, #{ says, all: the plants that will do, more: a clearer clue }, and each wish granted is
// a heart. Hearts bring presents for the garden, listed in the content by how many they take.

fn start(puzzle) { #{ found: [], first: -1, plant: (), grown: 0.0, fresh: false, says: "", moon: false, hearts: 0, guest: 0, wish: (), tries: 0, thanks: 0.0, given: false, clue: -1 } }

// A garden from before there were visitors and the moon
fn catch_up() { if this.hearts == () { this.moon = false; this.hearts = 0; this.guest = 0; this.wish = (); this.tries = 0; this.thanks = 0.0; this.given = false; } if this.clue == () { this.clue = -1; } }

fn names() { ["Red", "Yellow", "Blue", "Green", "Purple", "White"] }

// How many colors are open: three to begin with.
fn colors_open() {
    let count = this.found.len();
    if count >= 13 { 6 } else if count >= 9 { 5 } else if count >= 5 { 4 } else { 3 }
}

// Every pair of colors has its own number, whichever comes first.
fn pair_number(a, b) { let low = min(a, b); let high = max(a, b); high * (high + 1) / 2 + low }

// The moon rises over the garden once eight plants are found
fn has_moon() { this.found.len() >= 8 }
fn page() { if this.moon { 21 } else { 0 } }

fn spots() {
    this.catch_up();
    let list = [];
    for i in 0..this.colors_open() { list.push(#{ id: "c" + i, x: 0.02 + i * 0.16, y: 0.82, w: 0.155, h: 0.17, label: names()[i] + " goo" + (if this.first == i { ", chosen" } else { "" }) }); }
    if this.has_moon() { list.push(#{ id: "moon", x: 0.845, y: 0.125, w: 0.135, h: 0.135, label: if this.moon { "Let the sun rise" } else { "Let the moon rise" } }); }
    for p in 0..21 { let i = p + this.page(); let b = shelf(p); if this.found.contains(i) { list.push(#{ id: "p" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: content("plants")[i] }); } else { list.push(#{ id: "q" + i, x: b.x, y: b.y, w: b.w, h: b.h, label: "A plant still to find" }); } }
    list
}

fn shelf(i) { #{ x: 0.02 + (i % 7) * 0.138, y: 1.03 + (i / 7) * 0.16, w: 0.132, h: 0.15 } }

// The two colors that grow a plant.
fn mix_of(plant) { plant %= 21; let high = 0; while (high + 1) * (high + 2) / 2 <= plant { high += 1; } [plant - high * (high + 1) / 2, high] }

fn on_spot(id) {
    if id == "moon" { this.moon = !this.moon; this.first = -1; this.clue = -1; this.plant = (); this.says = if this.moon { "Moonlight! Every mix grows something else now" } else { "Good morning!" }; sound(if this.moon { "moon" } else { "pick" }); return true; }
    let i = parse_int(id.sub_string(1));
    // An empty place on the shelf tells half of what grows there
    if id.starts_with("q") {
        let half = mix_of(i)[1];
        if half >= this.colors_open() { this.clue = -1; this.says = "That one needs a color you haven't found yet"; sound("hm"); return true; }
        this.clue = i;
        this.says = "That one has " + names()[half].to_lower() + " in it, and...";
        sound("pick");
        return true;
    }
    if id.starts_with("p") {
        this.plant = i;
        this.grown = 0.6;
        this.fresh = false;
        this.given = false;
        this.first = -1;
        let mix = mix_of(i);
        this.says = content("plants")[i] + ": " + names()[mix[0]].to_lower() + " and " + names()[mix[1]].to_lower();
        sound("pick");
        return true;
    }
    if this.first < 0 {
        this.first = i;
        this.says = names()[i] + " and...";
        sound("pick");
        return true;
    }
    let plant = pair_number(this.first, i) + this.page();
    this.first = -1;
    this.plant = plant;
    this.grown = 0.0;
    this.given = false;
    this.fresh = !this.found.contains(plant);
    let open = this.colors_open();
    let moon = this.has_moon();
    if this.fresh { this.found.push(plant); if this.clue == plant { this.clue = -1; } }
    this.says = (if this.fresh { "New! " } else { "" }) + content("plants")[plant] + (if this.colors_open() > open { ". You found " + names()[open].to_lower() + " goo too!" } else if !moon && this.has_moon() { ". And look, the moon is coming up!" } else if this.fresh && this.found.len() == 42 { ". That's every plant there is!" } else { "" });
    if this.fresh { for i in 0..6 { burst(0.5, 0.35, "goo" + (i + 1), 7); } }
    if this.fresh && this.found.len() == 42 { fireworks(["goo2", "goo1", "goo4", "goo5"], 0.3); }
    if !moon && this.has_moon() { burst(0.91, 0.19, "moonlight", 26); }
    sound(if this.fresh { "new" } else { "grow" });
    true
}

fn on_frame(seconds) {
    this.catch_up();
    if this.thanks > 0.0 {
        this.thanks -= seconds;
        if this.thanks <= 0.0 { this.thanks = 0.0; this.next_guest(); }
    }
    if this.plant != () && this.grown < 1.0 {
        this.grown = min(this.grown + seconds * 0.9, 1.0);
        if this.grown >= 1.0 { this.has_grown(); }
        return true;
    }
    this.thanks > 0.0
}

/* ---- Visitors, and what they'd like ---- */

fn guest() { let all = content("guests"); all[this.guest % all.len()] }
fn some(list) { list[random(list.len())] }

// The visitor looks at what just grew, or was taken from the shelf
fn has_grown() {
    if this.wish == () { if this.thanks <= 0.0 && this.found.len() > 1 { this.next_guest(); } return; }
    if this.given { return; }
    this.given = true;
    if !this.wish.all.contains(this.plant) { this.tries += 1; sound("hm"); return; }
    let had = this.presents();
    // One never seen before, grown just for them, is worth two
    let more = if this.fresh { 2 } else { 1 };
    this.hearts += more;
    this.wish = ();
    this.thanks = 2.4;
    this.says = this.guest().who + " loves it" + (if this.presents() > had { (if demo() { ", and left " } else { ", and left you " }) + present(had) + "!" } else { "!" });
    sound("love");
    for i in 0..more { rise("+1", 0.86 - i * 0.12, 0.62, 0.07, "goo1"); }
    burst(0.9, 0.7, "goo1", 24);
    if this.presents() > had { fireworks(["goo2", "goo1", "goo4", "goo5"], 0.3); }
}

fn presents() { let n = 0; while this.hearts >= hearts_for(n) { n += 1; } n }
// How many hearts bring a present, and what it is: after those for the garden, a hat for the gardener now and then
fn hearts_for(n) { let all = content("presents"); if n < all.len() { all[n][0] } else { all[all.len() - 1][0] + 12 * (n - all.len() + 1) } }
fn present(n) { let all = content("presents"); if n < all.len() { all[n][1] } else { hat(n)[1] + " for the gardener" } }
fn hat(n) { let all = content("hats"); all[(n - content("presents").len()) % all.len()] }

fn next_guest() {
    this.guest += 1 + random(2);
    this.tries = 0;
    let open = this.colors_open();
    let day = [];
    for i in 0..open * (open + 1) / 2 { day.push(i); }
    let left = []; for p in day { if !this.found.contains(p) { left.push(p); } }
    let known = this.found.filter(|p| p < 21);
    let n = names();
    let a = random(open);
    // The first one is easy, and the rest ask for all sorts of things
    let kind = if this.hearts == 0 { 0 } else { random(9) };
    let wish = switch kind {
        1 if left.len() > 0 => { let p = some(left); let m = mix_of(p); #{ says: "I dreamt of a " + content("plants")[p] + ". It smelled a bit " + n[m[random(2)]].to_lower() + ".", all: [p] } }
        2 => { let many = 4 + some(known) % 5; #{ says: "One with " + ["four", "five", "six", "seven", "eight"][many - 4] + " petals, please. I'll count.", all: day.filter(|p| 4 + p % 5 == many) } }
        3 => #{ says: "One color all the way through. Like me!", all: day.filter(|p| { let m = mix_of(p); m[0] == m[1] }) },
        4 => #{ says: "Anything with no " + n[a].to_lower() + " in it. It makes me sneeze.", all: day.filter(|p| !mix_of(p).contains(a)) },
        5 if left.len() > 0 => #{ says: "Surprise me! One that nobody has seen yet.", all: left },
        6 | 7 if this.has_moon() => #{ says: "Something " + n[a].to_lower() + " that opens by moonlight.", all: day.filter(|p| mix_of(p).contains(a)).map(|p| p + 21), night: true },
        8 => { let p = some(day); let m = mix_of(p); if m[0] == m[1] { #{ says: "All " + n[a].to_lower() + ", petals and heart.", all: [a * (a + 3) / 2] } } else { #{ says: n[m[0]] + " petals around a " + n[m[1]].to_lower() + " heart, please.", all: [p] } } }
        _ => #{ says: "Something with " + n[a].to_lower() + " in it, please.", all: day.filter(|p| mix_of(p).contains(a)) }
    };
    // (By moonlight the same colors will do, unless it's a certain plant they're after)
    if wish.night == () && wish.all.len() > 1 && kind != 2 { for p in wish.all { if p < 21 { wish.all.push(p + 21); } } }
    let p = wish.all[0];
    let m = mix_of(p);
    wish.more = "Maybe " + n[m[0]].to_lower() + " and " + n[m[1]].to_lower() + (if p >= 21 { ", at night?" } else if wish.all.len() == 1 { ", by day?" } else { "?" });
    this.wish = wish;
    sound("hello");
}

// What the visitor says: the wish, and after two that weren't it, a clearer clue
fn guest_says() { if this.wish == () { () } else if this.tries >= 2 { this.wish.more } else { this.wish.says } }

// Visitors keep coming once every plant is found, so a garden is never over
fn finished() { false }

fn status() { this.catch_up(); if this.says != "" { this.says } else { "Choose two colors of goo to mix" } }

fn score() { this.found.len() }

// A flower around its middle. Its first color is the petals and its second the heart, and the pair picks its form.
fn flower(plant, x, y, size) {
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    let mix = mix_of(plant);
    if plant >= 21 { night_flower(plant - 21, mix, x, y, size); return; }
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

// By moonlight: two rings of slim petals, tipped with light, around a glowing heart
fn night_flower(plant, pair, x, y, size) {
    let one = mix("goo" + (pair[0] + 1), "moonlight", 0.25);
    let two = mix("goo" + (pair[1] + 1), "night", 0.2);
    plain_oval(x - size * 0.52, y - size * 0.52, size * 1.04, size * 1.04, fade("moonlight", 0.16));
    plain_oval(x - size * 0.4, y - size * 0.4, size * 0.8, size * 0.8, fade("moonlight", 0.16));
    let petals = 5 + plant % 4;
    for ring in 0..2 {
        for i in 0..petals {
            let turn = (i + ring * 0.5) * 360.0 / petals;
            let a = turn * 0.0174533;
            let long = size * (if ring == 0 { 0.44 } else { 0.32 });
            sign(["leaf", "drop", "petal"][plant % 3], x + sin(a) * long * 0.6 - size * 0.08, y - cos(a) * long * 0.6 - long * 0.5, size * 0.16, long, if ring == 0 { one } else { two }, turn);
            if ring == 0 { plain_oval(x + sin(a) * long * 1.1 - size * 0.025, y - cos(a) * long * 1.1 - size * 0.025, size * 0.05, size * 0.05, "moonlight"); }
        }
    }
    oval(x - size * 0.1, y - size * 0.1, size * 0.2, size * 0.2, "moonlight");
}

/* ---- The night, and the presents around the garden ---- */

fn draw_night() {
    let dark = glide("night", if this.moon { 1.0 } else { 0.0 });
    if dark < 0.01 { return; }
    plain_rect(-3.0, -2.0, 7.0, 6.0, fade("night", 0.88 * dark));
    for i in 0..22 { let s = 0.008 + luck(i) * 0.012; plain_oval(luck(i + 40), luck(i + 80) * 0.55, s, s, fade("moonlight", dark * (0.5 + 0.4 * wave(0.9, i * 1.7)))); }
}

fn butterfly(x, y, s, color) {
    let flap = 0.45 + 0.55 * abs(wave(5.0, x * 3.0));
    for side in [-1, 1] { let w = s * 0.5 * flap; oval(if side < 0 { x - w } else { x }, y - s * 0.4, w, s * 0.5, color); oval(if side < 0 { x - w * 0.8 } else { x }, y, w * 0.8, s * 0.36, mix(color, "ink", 0.15)); }
    rect(x - s * 0.05, y - s * 0.34, s * 0.1, s * 0.66, s * 0.05, "ink");
}

fn draw_behind(n) {
    if n > 7 { let bow = ["goo1", "goo2", "goo4", "goo3", "goo5"]; for i in 0..5 { let r = 0.62 - i * 0.026; ring(0.5 - r, 0.72 - r, r * 2.0, r * 2.0, 0.026, fade(bow[i], 0.42)); } }
    if n > 5 {
        // A windmill
        rect(0.095, 0.47, 0.05, 0.36, 0.015, "mill");
        let turn = 90.0 * wave(0.18, 0.0) + 45.0;
        for i in 0..4 { let a = (turn + i * 90.0) * 0.0174533; sign("petal", 0.12 + sin(a) * 0.065 - 0.026, 0.48 - cos(a) * 0.065 - 0.055, 0.052, 0.11, ["goo1", "goo2", "goo3", "goo4"][i], turn + i * 90.0); }
        oval(0.105, 0.465, 0.03, 0.03, "paper2");
    }
    if n > 3 {
        // Paper lanterns on a string
        for i in 0..6 {
            let x = 0.05 + i * 0.18; let y = 0.135 + 0.03 * abs(sin(i * 1.05));
            if i < 5 { line(x, y, x + 0.18, 0.135 + 0.03 * abs(sin((i + 1) * 1.05)), 0.004, "faint"); }
            if i == 0 || i == 5 { continue; }
            let s = 0.05 + 0.002 * wave(1.0, i);
            if this.moon { plain_oval(x - s, y - s * 0.4, s * 2.0, s * 2.0, fade("goo2", 0.22)); }
            oval(x - s / 2.0, y, s, s * 1.15, if this.moon { mix("goo2", ["goo1", "goo2", "goo4", "goo5"][i - 1], 0.4) } else { ["goo1", "goo2", "goo4", "goo5"][i - 1] });
        }
    }
}
fn draw_beside(n) {
    if n > 1 { for t in [[0.3, 0.05], [0.24, 0.036]] { let x = t[0]; let s = t[1]; rect(x - s * 0.22, 0.762 - s * 0.9, s * 0.44, s * 0.9, s * 0.15, "paper2"); oval(x - s * 0.7, 0.762 - s * 1.5, s * 1.4, s * 0.9, "goo1"); plain_oval(x - s * 0.35, 0.762 - s * 1.3, s * 0.26, s * 0.22, "paper2"); plain_oval(x + s * 0.12, 0.762 - s * 1.36, s * 0.3, s * 0.26, "paper2"); } }
    if n > 2 {
        // A snail that goes along the shelf and back
        let x = 0.5 + 0.22 * wave(0.12, 1.0); let way = if wave(0.12, 2.5708) > 0.0 { 1 } else { -1 };
        rect(x - 0.035, 0.745, 0.075, 0.018, 0.009, "snail"); oval(x + way * 0.03 - 0.011, 0.727, 0.022, 0.03, "snail"); oval(x - 0.022, 0.716, 0.042, 0.042, "goo5"); ring(x - 0.013, 0.725, 0.024, 0.024, 0.004, "paper2");
    }
    if n > 0 { butterfly(0.3 + 0.12 * wave(0.7, 0.0), 0.36 + 0.07 * wave(1.3, 0.6), 0.075, "goo6"); }
    if n > 4 { butterfly(0.72 + 0.1 * wave(0.6, 2.0), 0.42 + 0.08 * wave(1.1, 1.0), 0.065, "goo3"); butterfly(0.62 + 0.1 * wave(0.5, 4.0), 0.22 + 0.05 * wave(1.4, 2.0), 0.055, "goo2"); }
    if n > 6 && this.moon { for i in 0..9 { let x = 0.08 + luck(i + 7) * 0.84 + 0.03 * wave(0.7, i * 2.0); let y = 0.3 + luck(i + 21) * 0.4 + 0.03 * wave(0.9, i * 3.0); let g = 0.5 + 0.5 * wave(1.2, i * 1.3); plain_oval(x - 0.016, y - 0.016, 0.032, 0.032, fade("goo2", 0.3 * g)); plain_oval(x - 0.006, y - 0.006, 0.012, 0.012, fade("goo2", g)); } }
}

fn draw() {
    this.catch_up();
    this.draw_night();
    let gifts = this.presents();
    this.draw_behind(gifts);
    rect(0.0, 0.808, 1.0, 0.71, 0.04, "paper");
    // A stone ledge all the way across, that they stand on, and their shadows on it
    let dim = if this.moon { 0.6 } else { 0.0 };
    plain_rect(-1.6, 0.735, 4.2, 0.04, mix("#dfe3f2", "night", dim)); plain_rect(-1.6, 0.735, 4.2, 0.006, mix("#ffffff", "night", dim)); plain_rect(-1.6, 0.77, 4.2, 0.044, mix("#a4aed2", "night", dim)); plain_rect(-1.6, 0.77, 4.2, 0.008, mix("#7f8ab8", "night", dim));
    for i in -8..14 { plain_rect(i * 0.19 + 0.05, 0.736, 0.004, 0.034, mix("#b9c0dc", "night", dim)); plain_rect(i * 0.19 + 0.05, 0.778, 0.004, 0.036, mix("#8a94c0", "night", dim)); }
    for q in [[0.35, 0.34], [0.18, 0.17], [0.68, 0.13]] { plain_oval(q[0], 0.742, q[1], 0.026, "#3a2d5f38"); }
    // The pot, narrower at its foot, on a saucer
    rect(0.385, 0.744, 0.23, 0.02, 0.01, mix("pot", "ink", 0.18)); for i in 0..5 { rect(0.37 + i * 0.007, 0.64 + i * 0.022, 0.26 - i * 0.014, 0.03, 0.008, mix("pot", "ink", i * 0.035)); }
    for i in 0..5 { plain_oval(0.404 + i * 0.043, 0.683, 0.02, 0.02, "#ffe9d0b0"); }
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
    goo_wearing(#{ name: "gardener", x: 0.185, y: 0.615, size: 0.15, color: "gardener", mood: if this.fresh { "joy" } else { "" } }, if gifts > content("presents").len() { [hat(gifts - 1)[0]] } else { [] });
    ring(0.665, 0.655, 0.07, 0.08, 0.012, "can2");
    line(0.76, 0.735, 0.815, 0.675, 0.02, "can2");
    rect(0.69, 0.665, 0.09, 0.1, 0.018, "can");
    oval(0.795, 0.655, 0.04, 0.03, "can");
    if this.plant != () {
        let up = min(this.grown * 1.6, 1.0);
        let top = 0.61 - 0.3 * up;
        line(0.5, 0.61, 0.5, top, 0.018, "stem");
        if up > 0.5 { let sway = 5 * wave(1.1, 0.0); sign("leaf", 0.5 + 0.01, 0.42, 0.08 * up, 0.13 * up, "stem", 62 + sway); sign("leaf", 0.49 - 0.08 * up, 0.47, 0.08 * up, 0.13 * up, "stem", -62 + sway); }
        let open = limit((this.grown - 0.45) / 0.55, 0.0, 1.0);
        if open > 0.0 { flower(this.plant, 0.5, top, 0.42 * open); }
    }
    this.draw_beside(gifts);
    this.draw_guest();
    // Hearts, and how many the next present takes
    if this.hearts > 0 || this.wish != () {
        badge("heart", "goo1", this.hearts + "/" + hearts_for(gifts), 0.02, 0.15, 0.2);
    }
    if this.has_moon() {
        let g = grow("moon");
        oval(0.9125 - 0.0625 * g, 0.1925 - 0.0625 * g, 0.125 * g, 0.125 * g, if this.moon { "goo2" } else { "night" });
        if this.moon { plain_sign("sun", 0.873, 0.153, 0.079, 0.079, "paper2"); } else { plain_sign("moon", 0.877, 0.157, 0.071, 0.071, "moonlight"); }
    }
    let colors = ["goo1", "goo2", "goo3", "goo4", "goo5", "goo6"];
    for i in 0..6 {
        let x = 0.02 + i * 0.16;
        if i < this.colors_open() { goo(#{ name: "c" + i, x: x + 0.008, y: 0.835 - 0.012 * glide("up" + i, if this.first == i { 1.0 } else { 0.0 }), w: 0.138, h: 0.135, color: colors[i], mood: if this.first == i || this.fresh { "joy" } else { "" } }); if this.first == i { ring(x + 0.002, 0.825, 0.15, 0.155, 0.01, "ink"); } } else { ring(x + 0.03, 0.855, 0.095, 0.095, 0.006, "faint"); text("?", x + 0.077, 0.904, 0.06, "faint"); }
    }
    let page = this.page();
    for i in 0..21 {
        let b = shelf(i);
        dent(b.x, b.y, b.w, b.h, 0.015, "slot");
        if this.found.contains(i + page) { flower(i + page, b.x + b.w / 2, b.y + b.h / 2, 0.13 * grow("plant" + (i + page))); }
        else if this.clue == i + page { ring(b.x + 0.004, b.y + 0.004, b.w - 0.008, b.h - 0.008, 0.006, "goo2"); goo(#{ name: "clue", x: b.x + 0.012, y: b.y + 0.04, size: 0.062, color: colors[mix_of(i)[1]] }); text("+?", b.x + 0.1, b.y + b.h / 2, 0.042, "faint"); }
        else { text("?", b.x + b.w / 2, b.y + b.h / 2, 0.06, "faint"); }
    }
}

fn draw_guest() {
    if this.wish == () && this.thanks <= 0.0 { return; }
    let who = this.guest();
    let glad = this.wish == ();
    // Coming in from the side
    let x = 0.845 + 0.3 * (1.0 - grow("guest" + this.guest));
    let hop = if glad { abs(wave(6.0, 0.0)) * 0.03 } else { 0.0 };
    goo_wearing(#{ name: "guest" + this.guest, x: x, y: 0.662 - hop, size: 0.145, color: who.color, eyes: who.eyes, mood: if glad { "joy" } else if this.given && this.tries > 0 { "worried" } else { "happy" }, look_x: -0.6, look_y: -0.2 }, who.wears);
    let words = if glad { "Thank you! " + who.thanks } else { this.guest_says() };
    let size = fits(words, 0.92, 0.042);
    if words.len() > 40 { size = 0.037; }
    rect(0.02, 0.018, 0.96, if words.len() > 40 { 0.108 } else { 0.08 }, 0.036, "paper2");
    if words.len() <= 40 { text(words, 0.5, 0.06, size, "ink"); return; }
    let cut = 0; for i in 0..words.len() { if words.sub_string(i, 1) == " " && abs(i - words.len() / 2) < abs(cut - words.len() / 2) { cut = i; } }
    text(words.sub_string(0, cut), 0.5, 0.05, size, "ink"); text(words.sub_string(cut + 1), 0.5, 0.096, size, "ink");
}

/* ---- A demo ---- */
// A garden that's half found: each visitor's wish is read, and a plant that grants it is mixed, one that's still to be found first

fn watch_start() {
    this.found = []; let all = []; for i in 0..42 { all.push(i); }
    for i in shuffled(all).extract(0, 16 + random(14)) { this.found.push(i); }
    this.hearts = [3, 6, 11, 17][random(4)]; this.guest = random(5); this.acts = 0; this.next_guest();
}
fn next_press() {
    if this.thanks > 0.0 || (this.plant != () && this.grown < 1.0) { return (); }
    if this.wish == () { return ["wait", 0.5]; }
    if this.first < 0 && this.acts >= 6 { return "next"; }
    let to = (); for p in this.wish.all { if to == () || (this.found.contains(to) && !this.found.contains(p)) { to = p; } }
    if (to >= 21) != this.moon { return #{ act: ["spot", "moon"], rest: 1.2 }; }
    let m = mix_of(to);
    if this.first < 0 { return #{ act: ["spot", "c" + m[0]], aim: 2.4 }; }
    this.acts += 1;
    ["spot", "c" + if this.first == m[0] { m[1] } else { m[0] }]
}
