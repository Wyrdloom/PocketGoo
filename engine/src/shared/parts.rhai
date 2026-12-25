// What every game's script can use without writing it again. A game's own function of the same name, with as many
// inputs, takes the place of the one here, so `theme()` changes the colors and `hush()` can do more as a story ends.

/* ---- Colors ---- */

fn theme() { #{} }
// A color by what it's for: the theme's, or else the game's own color of that name, or else the usual one
fn paint(name) {
    theme()[name] ?? if has_color(name) { name } else {
        switch name {
            "shade" => "#1d1538c8", "panel" => "#fffffff2", "ink" => "#2b2340", "light" => "#ffffff", "star" | "gold" => "#ffc83d", "good" | "right" => "#2f9e55", "bad" | "wrong" => "#d23c4e",
            "button" => "#2f7de0", "off" | "closed" => "#8a86a0", "path" => "#f3dfae", "glow" => "#ffd84a", "slot" => "#00000030", "fan1" => "#58b8f0", "fan2" => "#ff8a5c", "fan3" => "#8fd160", "soft" => "#6d6286", "edge" => "#8f86c9", "todo" => "#ffffff50", _ => "#ffffff"
        }
    }
}

/* ---- Buttons, counters, and cards ---- */

// Words straight on a scene, with a dark edge, so they can be read on snow and clouds too
fn text_on_scene(words, x, y, size, color) {
    let far = size * 0.045;
    for d in [[-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0], [1.0, 1.6]] { text(words, x + d[0] * far, y + d[1] * far, size, "#1b1236a0"); }
    text(words, x, y, size, color);
}

// The largest letters, up to `most`, that fit words in a width
fn fits(words, wide, most) { min(most, wide * 1.75 / max(("" + words).len(), 1)) }

// Words in a dark pill, and the same with a sign before them
fn badge(words, x, y, w) { rect(x, y, w, 0.085, 0.042, paint("shade")); text(words, x + w / 2.0, y + 0.044, fits(words, w - 0.04, 0.048), paint("light")); }
fn badge(sign_name, color, words, x, y, w) { rect(x, y, w, 0.085, 0.042, paint("shade")); sign(sign_name, x + 0.018, y + 0.014, 0.057, 0.057, color); text(words, x + 0.085 + (w - 0.1) / 2.0, y + 0.044, fits(words, w - 0.11, 0.048), paint("light")); }

fn coin_badge(words, x, y, w) { rect(x, y, w, 0.085, 0.042, paint("shade")); oval(x + 0.017, y + 0.0155, 0.054, 0.054, paint("gold")); text(words, x + 0.08 + (w - 0.095) / 2.0, y + 0.044, fits(words, w - 0.105, 0.05), paint("light")); }
// Three stars in a pill, `n` of them bright
fn star_badge(n, x, y, w) {
    rect(x, y, w, 0.085, 0.042, paint("shade"));
    let step = (w - 0.03) / 3.0;
    let size = min(step * 0.9, 0.068);
    for i in 0..3 { sign("star", x + 0.015 + step * (i + 0.5) - size / 2.0, y + 0.042 - size / 2.0, size, size, if i < n { paint("star") } else { fade(paint("light"), 0.22) }); }
}
// A few words in the middle at a height, such as what to do first
fn hint(words, y) {
    let size = min(0.046, 1.5 / words.len());
    let w = words.len() * size * 0.53 + 0.09;
    rect(0.5 - w / 2.0, y - 0.044, w, 0.088, 0.044, paint("shade"));
    text(words, 0.5, y + 0.002, size, paint("light"));
}
// Words across the view, on two lines when they're long
fn lines_in_pill(words, y) {
    let cut = -1;
    let half = words.len() / 2;
    if words.len() > 46 { for i in 0..words.len() { if words.sub_string(i, 1) == " " && (cut < 0 || abs(i - half) < abs(cut - half)) { cut = i; } } }
    if cut < 0 { rect(0.04, y - 0.035, 0.92, 0.07, 0.03, paint("shade")); text(words, 0.5, y + 0.003, 0.037, paint("light")); }
    else { rect(0.04, y - 0.055, 0.92, 0.105, 0.03, paint("shade")); text(words.sub_string(0, cut), 0.5, y - 0.025, 0.035, paint("light")); text(words.sub_string(cut + 1), 0.5, y + 0.022, 0.035, paint("light")); }
}
// How full something is, from 0 to 1
fn bar(part, x, y, w, h, color) {
    rect(x, y, w, h, h / 2.0, paint("shade"));
    let edge = min(h * 0.14, 0.008);
    let full = (w - edge * 2.0) * limit(part * 1.0, 0.0, 1.0);
    if full > h * 0.8 { rect(x + edge, y + edge, full, h - edge * 2.0, h / 2.0 - edge, color); }
}
// 65 seconds as 1:05
fn minutes(seconds) { let s = max(seconds, 0).to_int(); (s / 60) + ":" + (if s % 60 < 10 { "0" } else { "" }) + s % 60 }

// A spot drawn as a button. `on` is false for one that can't be pressed now
fn draw_button(b, words, color, on) {
    rect(b.x, b.y, b.w, b.h, min(b.h * 0.42, 0.055), if on { color } else { paint("off") });
    text(words, b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, fits(words, b.w - 0.05, min(b.h * 0.46, 0.056)), paint(if on && color == paint("button") { "button_ink" } else { "light" }));
}
fn draw_button(b, words) { draw_button(b, words, paint("button"), true); }
fn spot_named(list, id) { for s in list { if s.id == id { return s; } } () }

// A small button at the top, to begin a level again while it's played
fn again_button(label) { #{ id: "again", x: 0.36, y: 0.035, w: 0.28, h: 0.075, label: label } }

// The end of a level: spots for up to three buttons, given as [id, words, and words for a screen reader when
// those say too little], with the main one first, and the card itself
fn card_top() { view_height() / 2.0 - 0.36 }
fn card_spots(buttons) {
    let all = [];
    let y = card_top() + 0.54;
    let n = buttons.len();
    for i in 0..n {
        let one = if i == 0 { #{ x: if n == 1 { 0.14 } else { 0.48 }, w: if n == 1 { 0.72 } else { 0.4 } } } else { let w = (0.34 - (n - 2) * 0.02) / (n - 1); #{ x: 0.12 + (i - 1) * (w + 0.02), w: w } };
        one.id = buttons[i][0]; one.label = if buttons[i].len() > 2 { buttons[i][2] } else { buttons[i][1] }; one.y = y; one.h = 0.13;
        all.push(one);
    }
    all
}
// `card` has a title, whether it went well (good), and may have stars (0 to 3), says, and a goo to show with its color, mood, and wears
fn draw_card(card, buttons) { draw_card_at(card, buttons, card_spots(buttons), card_top()); }
fn draw_card_at(card, buttons, spots, y) {
    // The game steps back into the dusk, so the card is what's looked at
    plain_rect(-2.0, -0.6, 5.0, view_height() + 1.2, fade("#141030", 0.4 * limit(grow("card dusk"), 0.0, 1.0)));
    rect(0.06, y, 0.88, 0.72, 0.07, paint("shade"));
    rect(0.08, y + 0.02, 0.84, 0.68, 0.055, paint("panel"));
    // Its title is on a ribbon that folds back behind it at both ends, in a soft plum when it isn't won yet
    let band = if card.good { mix(paint("good"), "#1d1538", 0.16) } else { mix(paint("bad"), "#4a3aa0", 0.5) }; let fold = mix(band, "#1d1538", 0.45);
    for side in [-1, 1] { rect(0.5 + side * 0.435 - 0.05, y + 0.022, 0.1, 0.1, 0.014, fold); }
    rect(0.07, y - 0.012, 0.86, 0.118, 0.026, band);
    text(card.title, 0.5, y + 0.049, fits(card.title, 0.76, 0.072), "#ffffff");
    // (With nothing said below them, the goo and the stars take that room too)
    let size = if card.says != () { 0.22 } else if card.stars == () { 0.29 } else { 0.25 };
    let mid = y + if card.says == () { 0.34 } else { 0.285 };
    let star = paint("star");
    if card.goo != () && card.good {
        let x = if card.stars == () { 0.5 } else { 0.255 };
        glow(x - 0.05, mid - 0.05, 0.1, 0.1, 0.1, fade(star, 0.5));
        for i in 0..10 { let a = i * 0.62832 + wave(0.12, 0) * 0.5; let far = size * (0.66 + 0.05 * wave(1.6, i * 2.1)); line(x + sin(a) * size * 0.55, mid - cos(a) * size * 0.55, x + sin(a) * far, mid - cos(a) * far, 0.012, fade(star, 0.55)); }
    }
    if card.stars != () {
        // In an arc, with the middle one a little higher and larger
        let left = if card.goo == () { 0.32 } else { 0.485 };
        let w = if card.goo == () { 0.18 } else { 0.145 };
        for i in 0..3 {
            let up = if i == 1 { w * 0.14 } else { 0.0 }; let g = (if i < card.stars { grow("card star" + i) } else { 1.0 }) * w * if i == 1 { 1.06 } else { 0.94 }; let lean = (i - 1) * 9.0;
            sign("star", left + i * w - g / 2.0, mid - up - g / 2.0, g, g, if i < card.stars { star } else { fade(paint("off"), 0.4) }, lean);
        }
    }
    // (With something on, it stands a little lower, so a hat stays clear of the title)
    let wears = card.wears ?? [];
    if card.goo != () { goo_wearing(#{ name: "card goo", x: if card.stars == () { 0.5 - size / 2.0 } else { 0.255 - size / 2.0 }, y: mid - size * 0.52 + if wears.len() > 0 { 0.02 } else { 0.0 }, size: size, color: card.goo, mood: card.mood ?? if card.good { "joy" } else { "sad" } }, wears); }
    // (Long words go on two lines about as wide as each other, before they get small)
    if card.says != () { let one = fits(card.says, 0.76, 0.046); if one < 0.04 { let w = limit(0.0196 / one, 0.5, 0.76); text_box(card.says, 0.5 - w / 2.0, y + 0.413, w, 0.115, 0.043, paint("ink")); } else { text(card.says, 0.5, y + 0.455, one, paint("ink")); } }
    // The main button, and quieter ones beside it with words all of one size
    if spots.len() == 0 { return; }
    draw_button(spots[0], buttons[0][1], paint("button"), true);
    let small = 0.05;
    for i in 1..spots.len() { small = min(small, fits(buttons[i][1], spots[i].w - 0.034, small)); }
    for i in 1..spots.len() { let b = spots[i]; rect(b.x, b.y, b.w, b.h, 0.055, paint("off")); text(buttons[i][1], b.x + b.w / 2.0, b.y + b.h / 2.0 + 0.002, small, paint("light")); }
}

// Four bursts across the view when something is won, each in a color
fn fireworks(colors, y) { for i in 0..4 { burst(0.2 + i * 0.2, y, colors[i % colors.len()], 22); } }

/* ---- Odds and ends ---- */

// One of a list, by chance, and a number from 0 to 1 that is always the same for the same whole number, for scenery
fn pick(list) { list[random(list.len())] }
fn luck(n) { ((n * 7919 + 1301) * (n % 13 + 5) % 997).abs() / 997.0 }
// A whole number from 0 to below it, by a chance that goes the same way again from the same `luck` in the state, which is any
// whole number above 0: set it from the level or the day, and everybody gets the same one
fn dice(below) { this.luck = (this.luck * 48271) % 2147483647; (this.luck / 128) % below }
// Where the dots of 1 to 6 are on a die, a domino, or a card: [x, y] from its middle, each -1, 0, or 1. None for 0
fn pip_places(n) { [[], [[0, 0]], [[-1, -1], [1, 1]], [[-1, -1], [0, 0], [1, 1]], [[-1, -1], [1, 1], [-1, 1], [1, -1]], [[-1, -1], [1, 1], [-1, 1], [1, -1], [0, 0]], [[-1, -1], [1, 1], [-1, 1], [1, -1], [-1, 0], [1, 0]]][n] }

// Fills part of a map made of rows of letters, which it gives back, and each row as one text, for a level a script makes
fn fill(rows, x, y, w, h, letter) { for r in y..y + h { for i in x..x + w { rows[r][i] = letter; } } rows }
fn as_text(rows) { let all = []; for row in rows { let line = ""; for letter in row { line += letter; } all.push(line); } all }

// Words that rise from a place in the scene, kept inside the view. The camera is set first
fn rise_at(words, x, y, z, size, color) { let at = on_screen(x, y, z); if at != () { rise(words, limit(at.x, 0.2, 0.8), limit(at.y, 0.12, view_height() - 0.12), size, color); } }

/* ---- Things to buy with what was earned ---- */
// An item has an id, name, sign, color, price, and may have level and most. One with nothing more to buy has no price.

fn shop_spots(items, y, h) {
    let all = [];
    let n = items.len();
    let w = (0.94 - (n - 1) * 0.018) / n;
    for i in 0..n { let it = items[i]; all.push(#{ id: it.id, x: 0.03 + i * (w + 0.018), y: y, w: w, h: h, label: it.name + if it.price == () { ", as good as it gets" } else { ", " + counted(it.price, "coin") } }); }
    all
}
fn draw_shop(items, coins, y, h) {
    let spots = shop_spots(items, y, h);
    for i in 0..items.len() {
        let it = items[i];
        let s = spots[i];
        let on = it.price != () && it.price <= coins;
        let mid = s.x + s.w / 2.0;
        let size = min(s.w * 0.5, h * 0.36);
        rect(s.x, s.y, s.w, s.h, 0.035, paint("shade"));
        sign(it.sign, mid - size / 2.0, s.y + h * 0.06, size, size, it.color ?? paint("star"));
        text(it.name, mid, s.y + h * 0.53, fits(it.name, s.w - 0.02, 0.038), paint("light"));
        if it.most != () { for k in 0..min(it.most, 8) { plain_oval(mid - min(it.most, 8) * 0.0105 + k * 0.021 + 0.002, s.y + h * 0.61, 0.016, 0.016, if k < it.level { paint("star") } else { fade(paint("light"), 0.3) }); } }
        rect(s.x + 0.014, s.y + h * 0.72, s.w - 0.028, h * 0.23, 0.026, if on { paint("good") } else { fade(paint("off"), 0.8) });
        text(if it.price == () { "Done" } else { short(it.price) }, mid, s.y + h * 0.838, min(h * 0.15, 0.045), paint("light"));
    }
}
// What the next level of something costs, when each costs `times` as much as the last
fn price_at(first, times, level) { let p = first * 1.0; for i in 0..level { p *= times; } if p < 100.0 { p.round().to_int() } else { (p / 5.0).round().to_int() * 5 } }
// The same when each costs a step more than the last did: 40, 120, 240, 400
fn price_by_steps(first, level) { first * (level + 1) * (level + 2) / 2 }
// 1234567 as 1.2M
fn short(n) {
    let v = n * 1.0;
    let sizes = [[1000000000.0, "B"], [1000000.0, "M"], [10000.0, "K"]];
    for s in sizes { if v >= s[0] { let by = if s[1] == "K" { 1000.0 } else { s[0] }; let part = (v / by * 10.0).floor() / 10.0; return (if part >= 100.0 || part == part.floor() { "" + part.floor().to_int() } else { "" + part }) + s[1]; } }
    "" + v.floor().to_int()
}

/* ---- Time that passes while nobody plays ---- */

// Seconds since the last call, at most `cap`. A clock that was set back counts as no time, and goes on from there.
fn time_away(cap) {
    let now = clock();
    if now == 0 || now == 0.0 { return 0.0; }
    let last = this.last_seen;
    this.last_seen = now;
    if last == () || now <= last { return 0.0; }
    min((now - last) * 1.0, cap * 1.0)
}

// Words that never belong in a game are kept in `content` ("hushed") with every letter moved on by one, so nobody reads
// them there. Anything that isn't a letter becomes a dot, so words on two sides of one never join up.
fn hidden_word(word) {
    let abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZA"; let out = "";
    for letter in word.to_upper() { let i = abc.index_of(letter); out += if i >= 0 { abc.sub_string(i + 1, 1) } else { "." }; }
    out
}
fn has_hushed(words) { let h = hidden_word(words); for w in content("hushed") { if h.contains(w) { return true; } } false }

/// "1 move" or "3 moves": a number and its word, for a word that takes an s.
fn counted(n, word) { "" + n + " " + word + if n == 1 { "" } else { "s" } }

// The camera for a scene that has a part of its own when the parts are side by side: whatever it shows from `top` down in the
// view upright, it shows in part `n` then, as much larger. `eye` and `at` are [x, y, z], as for `camera`
fn camera_in(n, top, eye, at, angle) {
    let part = shown_part(n);
    if part == () { camera(eye[0], eye[1], eye[2], at[0], at[1], at[2], angle); return; }
    let size = part[2]; let half = view_height() / 2.0; let wide = tan(angle / 114.59156) / size;
    let back = [eye[0] - at[0], eye[1] - at[1], eye[2] - at[2]]; let far = sqrt(back[0] * back[0] + back[1] * back[1] + back[2] * back[2]);
    for k in 0..3 { back[k] /= far; }
    let flat = sqrt(back[0] * back[0] + back[2] * back[2]); let right = [back[2] / flat, 0.0, -back[0] / flat];
    let up = [back[1] * right[2], flat, -back[1] * right[0]];
    let x = -(part[0] + 0.5 * size - 0.5) * wide * far * 2.0; let y = (part[1] + (half - top) * size - half) * wide * far * 2.0;
    for k in 0..3 { let by = right[k] * x + up[k] * y; eye[k] += by; at[k] += by; }
    camera(eye[0], eye[1], eye[2], at[0], at[1], at[2], 114.59156 * atan(wide));
}
