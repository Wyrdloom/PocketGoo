/* ---- Small pictures of what a goo can wear, to choose from ---- */

// The usual color of a part, or the game's own color of that name
fn worn_color(name) { if has_color(name) { name } else { #{ pink: "#ff77ae", red: "#ef4d4d", orange: "#ff9142", yellow: "#ffc928", green: "#62cf55", mint: "#4fd6b8", blue: "#45a8f5", violet: "#a873f0", white: "#f4f1fa", night: "#4a4668", wood: "#8a5530", ink: "#3a2d3f", light: "#ffffff", star: "#ffe27a", leaves: "#5aa844" }[name] } }

// What something to wear is called, such as "Party hat"
fn worn_name(name) {
    if name == "headphones" { return "Headset"; }
    if name == "surprised" { return "Wow"; }
    let words = name.split("_");
    let out = "";
    for w in words { out += (if out == "" { w.sub_string(0, 1).to_upper() + w.sub_string(1) } else { " " + w }); }
    out
}

// Something to wear, in a box `s` wide, in its own color when `c` is ""
fn worn_picture(name, x, y, s, c) {
    let in_color = |own| if c == "" { own } else { c };
    let own_pink = worn_color("pink");
    let own_yellow = worn_color("yellow");
    let own_night = worn_color("night");
    let own_red = worn_color("red");
    let own_violet = worn_color("violet");
    let own_star = worn_color("star");
    let own_blue = worn_color("blue");
    let own_white = worn_color("white");
    let own_leaves = worn_color("leaves");
    let own_wood = worn_color("wood");
    let own_ink = worn_color("ink");
    let own_green = worn_color("green");
    let own_orange = worn_color("orange");
    let own_light = worn_color("light");
    let own_mint = worn_color("mint");
    switch name {
        "party_hat" => {
            worn_cone(x + s * 0.18, y + s * 0.16, s * 0.64, s * 0.76, in_color.call(own_pink));
            for d in [[0.45, 0.42], [0.34, 0.68], [0.56, 0.7]] { plain_oval(x + s * d[0], y + s * d[1], s * 0.12, s * 0.12, own_yellow); }
            oval(x + s * 0.39, y + s * 0.04, s * 0.22, s * 0.22, own_yellow);
        }
        "top_hat" => { rect(x + s * 0.24, y + s * 0.1, s * 0.52, s * 0.72, s * 0.05, in_color.call(own_night)); plain_rect(x + s * 0.24, y + s * 0.6, s * 0.52, s * 0.13, own_red); rect(x + s * 0.06, y + s * 0.74, s * 0.88, s * 0.16, s * 0.08, in_color.call(own_night)); }
        "crown" => { sign("crown", x + s * 0.06, y + s * 0.08, s * 0.88, s * 0.84, in_color.call(own_yellow)); plain_oval(x + s * 0.43, y + s * 0.62, s * 0.14, s * 0.14, own_red); }
        "straw_hat" => { oval(x + s * 0.02, y + s * 0.52, s * 0.96, s * 0.34, in_color.call(own_yellow)); oval(x + s * 0.24, y + s * 0.18, s * 0.52, s * 0.56, in_color.call(own_yellow)); plain_rect(x + s * 0.25, y + s * 0.52, s * 0.5, s * 0.11, own_red); }
        "wizard_hat" => { oval(x + s * 0.02, y + s * 0.7, s * 0.96, s * 0.24, in_color.call(own_violet)); worn_cone(x + s * 0.2, y + s * 0.02, s * 0.6, s * 0.84, in_color.call(own_violet)); plain_sign("star", x + s * 0.38, y + s * 0.46, s * 0.26, s * 0.26, own_star); }
        "beanie" => { oval(x + s * 0.12, y + s * 0.2, s * 0.76, s * 0.8, in_color.call(own_blue)); rect(x + s * 0.06, y + s * 0.62, s * 0.88, s * 0.28, s * 0.1, own_white); oval(x + s * 0.38, y + s * 0.03, s * 0.24, s * 0.24, own_white); }
        "chef_hat" => { for p in [[0.06, 0.2], [0.5, 0.2], [0.27, 0.06]] { oval(x + s * p[0], y + s * p[1], s * 0.46, s * 0.46, in_color.call(own_white)); } rect(x + s * 0.22, y + s * 0.46, s * 0.56, s * 0.44, s * 0.06, in_color.call(own_white)); }
        "bow" | "bow_tie" => {
            sign("leaf", x + s * 0.02, y + s * 0.2, s * 0.44, s * 0.6, in_color.call(if name == "bow" { own_pink } else { own_red }), 65);
            sign("leaf", x + s * 0.54, y + s * 0.2, s * 0.44, s * 0.6, in_color.call(if name == "bow" { own_pink } else { own_red }), -65);
            oval(x + s * 0.37, y + s * 0.37, s * 0.26, s * 0.26, in_color.call(if name == "bow" { own_pink } else { own_red }));
        }
        "flowers" => { for f in [[0.02, 0.36, own_pink], [0.54, 0.36, own_violet], [0.27, 0.14, own_yellow]] { worn_flower(x + s * f[0], y + s * f[1], s * 0.45, in_color.call(f[2])); } }
        "flower" => { tube([[x + s * 0.5, y + s * 0.5], [x + s * 0.5, y + s * 0.95]], s * 0.08, own_leaves); worn_flower(x + s * 0.2, y + s * 0.02, s * 0.6, in_color.call(own_pink)); }
        "halo" => { ring(x + s * 0.03, y + s * 0.3, s * 0.94, s * 0.48, s * 0.18, own_wood); ring(x + s * 0.06, y + s * 0.3, s * 0.88, s * 0.42, s * 0.12, in_color.call(own_yellow)); }
        "horns" => { sign("leaf", x + s * 0.1, y + s * 0.12, s * 0.32, s * 0.78, in_color.call(own_red), -18); sign("leaf", x + s * 0.58, y + s * 0.12, s * 0.32, s * 0.78, in_color.call(own_red), 18); }
        "headphones" => { ring(x + s * 0.12, y + s * 0.1, s * 0.76, s * 0.8, s * 0.09, own_ink); for e in [0.02, 0.7] { rect(x + s * e, y + s * 0.42, s * 0.28, s * 0.44, s * 0.12, in_color.call(own_blue)); } }
        "sprout" => { tube([[x + s * 0.5, y + s * 0.42], [x + s * 0.5, y + s * 0.95]], s * 0.09, own_leaves); sign("leaf", x + s * 0.1, y + s * 0.06, s * 0.3, s * 0.56, in_color.call(own_green), -55); sign("leaf", x + s * 0.6, y + s * 0.06, s * 0.3, s * 0.56, in_color.call(own_green), 55); }
        "helmet" => { oval(x + s * 0.08, y + s * 0.14, s * 0.84, s * 0.84, in_color.call(own_orange)); rect(x + s * 0.02, y + s * 0.62, s * 0.96, s * 0.2, s * 0.08, in_color.call(own_orange)); plain_rect(x + s * 0.43, y + s * 0.17, s * 0.14, s * 0.45, fade(own_light, 0.6)); }
        "glasses" | "sunglasses" => {
            plain_rect(x + s * 0.4, y + s * 0.44, s * 0.2, s * 0.07, own_ink);
            for e in [0.02, 0.54] { if name == "glasses" { ring(x + s * e, y + s * 0.28, s * 0.44, s * 0.44, s * 0.07, in_color.call(own_ink)); } else { rect(x + s * e, y + s * 0.32, s * 0.44, s * 0.36, s * 0.12, in_color.call(own_ink)); } }
        }
        "monocle" => { ring(x + s * 0.2, y + s * 0.08, s * 0.56, s * 0.56, s * 0.09, in_color.call(own_yellow)); tube([[x + s * 0.72, y + s * 0.5], [x + s * 0.8, y + s * 0.95]], s * 0.04, in_color.call(own_yellow)); }
        "moustache" => { sign("leaf", x + s * 0.1, y + s * 0.2, s * 0.34, s * 0.62, in_color.call(own_ink), 68); sign("leaf", x + s * 0.56, y + s * 0.2, s * 0.34, s * 0.62, in_color.call(own_ink), -68); }
        "bunny_ears" => { for e in [[0.16, -12], [0.56, 12]] { oval(x + s * e[0], y + s * 0.06, s * 0.28, s * 0.88, in_color.call(own_white)); plain_oval(x + s * (e[0] + 0.075), y + s * 0.2, s * 0.13, s * 0.62, own_pink); } }
        "cat_ears" | "fox_ears" => {
            let tall = if name == "cat_ears" { 0.6 } else { 0.86 };
            for e in [0.04, 0.54] { triangle(x + s * e, y + s * (0.94 - tall), s * 0.42, s * tall, in_color.call(if name == "cat_ears" { own_yellow } else { own_orange })); plain_triangle(x + s * (e + 0.11), y + s * (0.92 - tall * 0.58), s * 0.2, s * tall * 0.52, if name == "cat_ears" { own_pink } else { own_white }); }
        }
        "bear_ears" => { for e in [0.02, 0.52] { oval(x + s * e, y + s * 0.26, s * 0.46, s * 0.46, in_color.call(own_orange)); plain_oval(x + s * (e + 0.11), y + s * 0.37, s * 0.24, s * 0.24, own_yellow); } }
        "floppy_ears" => { oval(x + s * 0.02, y + s * 0.16, s * 0.34, s * 0.76, in_color.call(own_orange)); oval(x + s * 0.64, y + s * 0.16, s * 0.34, s * 0.76, in_color.call(own_orange)); tube([[x + s * 0.2, y + s * 0.24], [x + s * 0.5, y + s * 0.14], [x + s * 0.8, y + s * 0.24]], s * 0.12, in_color.call(own_orange)); }
        "antennae" => { for e in [[0.42, 0.18], [0.58, 0.82]] { tube([[x + s * e[0], y + s * 0.94], [x + s * e[1], y + s * 0.24]], s * 0.07, own_ink); oval(x + s * (e[1] - 0.15), y + s * 0.05, s * 0.3, s * 0.3, in_color.call(own_yellow)); } }
        "antlers" => { for e in [-1.0, 1.0] { let m = x + s * 0.5; tube([[m + s * e * 0.08, y + s * 0.94], [m + s * e * 0.24, y + s * 0.5], [m + s * e * 0.22, y + s * 0.1]], s * 0.09, in_color.call(own_wood)); tube([[m + s * e * 0.22, y + s * 0.56], [m + s * e * 0.44, y + s * 0.3]], s * 0.08, in_color.call(own_wood)); } }
        "unicorn_horn" => { triangle(x + s * 0.3, y + s * 0.04, s * 0.4, s * 0.9, in_color.call(own_yellow)); for l in [[0.42, 0.6, 0.42], [0.39, 0.63, 0.62], [0.36, 0.66, 0.8]] { line(x + s * l[0], y + s * (l[2] + 0.05), x + s * l[1], y + s * (l[2] - 0.04), s * 0.035, fade(own_wood, 0.5)); } }
        "puff_tail" => { for p in [[0.08, 0.3, 0.54], [0.4, 0.36, 0.5], [0.26, 0.1, 0.5]] { oval(x + s * p[0], y + s * p[1], s * p[2], s * p[2], in_color.call(own_white)); } }
        "lizard_tail" => { for i in 0..4 { triangle(x + s * (0.12 + i * 0.19), y + s * (0.36 - i * 0.07), s * 0.17, s * 0.22, own_yellow); } for i in 0..6 { let d = 0.46 - i * 0.06; oval(x + s * (0.02 + i * 0.16), y + s * (0.5 - i * 0.055), s * d, s * d, in_color.call(own_green)); } }
        "fox_tail" => { sign("leaf", x + s * 0.14, y + s * 0.02, s * 0.72, s * 0.96, in_color.call(own_orange), 24); sign("leaf", x + s * 0.5, y + s * 0.03, s * 0.32, s * 0.42, own_white, 24); }
        "curly_tail" => { let all = []; for i in 0..14 { let a = i * 0.72; let far = 0.4 - i * 0.022; all.push([x + s * (0.5 + sin(a) * far), y + s * (0.5 + cos(a) * far)]); } tube(all, s * 0.13, in_color.call(own_pink)); }
        "fish_tail" => { sign("leaf", x + s * 0.42, y + s * 0.02, s * 0.4, s * 0.6, in_color.call(own_blue), 42); sign("leaf", x + s * 0.42, y + s * 0.4, s * 0.4, s * 0.6, in_color.call(own_blue), 138); oval(x + s * 0.02, y + s * 0.34, s * 0.6, s * 0.34, in_color.call(own_blue)); }
        "butterfly_wings" => { for e in [[0.02, 0.06, 0.46, 0.5], [0.52, 0.06, 0.46, 0.5], [0.1, 0.5, 0.36, 0.4], [0.54, 0.5, 0.36, 0.4]] { oval(x + s * e[0], y + s * e[1], s * e[2], s * e[3], in_color.call(own_violet)); plain_oval(x + s * (e[0] + e[2] * 0.3), y + s * (e[1] + e[3] * 0.3), s * e[2] * 0.4, s * e[3] * 0.4, own_yellow); } }
        "spikes" => { for i in 0..4 { let w = 0.3 - i * 0.025; triangle(x + s * (0.02 + i * 0.235), y + s * (0.14 + i * 0.1), s * w, s * (0.62 - i * 0.07), in_color.call(own_yellow)); } }
        "shell" => { oval(x + s * 0.04, y + s * 0.1, s * 0.92, s * 0.82, own_yellow); oval(x + s * 0.1, y + s * 0.14, s * 0.8, s * 0.7, in_color.call(own_mint)); for p in [[0.4, 0.38], [0.2, 0.3], [0.6, 0.3], [0.26, 0.56], [0.56, 0.56]] { plain_oval(x + s * p[0], y + s * p[1], s * 0.18, s * 0.18, own_yellow); } }
        "scarf" => { rect(x + s * 0.58, y + s * 0.4, s * 0.24, s * 0.54, s * 0.06, in_color.call(own_red)); rect(x + s * 0.06, y + s * 0.2, s * 0.88, s * 0.32, s * 0.16, in_color.call(own_red)); plain_rect(x + s * 0.6, y + s * 0.76, s * 0.2, s * 0.07, own_white); }
        "wings" | "bat_wings" => { for w in [[0.04, -28], [0.52, 28]] { for f in 0..3 { sign("leaf", x + s * (w[0] + 0.05), y + s * (0.05 + f * 0.14), s * 0.34, s * (0.74 - f * 0.1), in_color.call(if name == "wings" { own_white } else { own_night }), w[1] * (1 + f)); } } }
        "cape" => { worn_cone(x + s * 0.08, y + s * 0.06, s * 0.84, s * 0.88, in_color.call(own_red)); oval(x + s * 0.38, y + s * 0.06, s * 0.24, s * 0.2, own_yellow); }
        "backpack" => { rect(x + s * 0.14, y + s * 0.08, s * 0.72, s * 0.84, s * 0.2, in_color.call(own_orange)); rect(x + s * 0.24, y + s * 0.5, s * 0.52, s * 0.32, s * 0.08, in_color.call(own_orange)); plain_rect(x + s * 0.42, y + s * 0.46, s * 0.16, s * 0.12, own_yellow); }
        "sword" => { tube([[x + s * 0.4, y + s * 0.6], [x + s * 0.88, y + s * 0.12]], s * 0.15, in_color.call(own_white)); tube([[x + s * 0.22, y + s * 0.48], [x + s * 0.52, y + s * 0.78]], s * 0.12, own_yellow); tube([[x + s * 0.14, y + s * 0.86], [x + s * 0.32, y + s * 0.68]], s * 0.12, own_wood); }
        "wand" => { tube([[x + s * 0.14, y + s * 0.88], [x + s * 0.6, y + s * 0.42]], s * 0.1, own_wood); sign("star", x + s * 0.4, y + s * 0.02, s * 0.56, s * 0.56, in_color.call(own_yellow)); }
        "shield" => { sign("shield", x + s * 0.12, y + s * 0.06, s * 0.76, s * 0.88, in_color.call(own_blue)); plain_sign("star", x + s * 0.32, y + s * 0.26, s * 0.36, s * 0.36, own_light); }
        "balloon" => { tube([[x + s * 0.5, y + s * 0.7], [x + s * 0.46, y + s * 0.98]], s * 0.03, own_ink); oval(x + s * 0.2, y + s * 0.02, s * 0.6, s * 0.7, in_color.call(own_red)); }
        _ => { tube([[x + s * 0.2, y + s * 0.9], [x + s * 0.7, y + s * 0.34]], s * 0.11, own_wood); tube([[x + s * 0.34, y + s * 0.14], [x + s * 0.76, y + s * 0.26], [x + s * 0.92, y + s * 0.66]], s * 0.15, in_color.call(own_white)); }
    }
}

// A flat goo, given as for goo(), with small pictures of what it wears, which a flat goo has none of by itself
fn goo_wearing(how, wears) {
    let s = how.size;
    for name in wears { worn_behind(name, how.x, how.y, s); }
    goo(how);
    for name in wears { worn_in_front(name, how.x, how.y, s); }
}

// What's on a flat goo's back, which shows past its sides
fn worn_behind(name, x, y, s) {
    switch name {
        "wings" | "bat_wings" => {
            let c = worn_color(if name == "wings" { "white" } else { "night" });
            for f in 0..3 {
                let far = 0.62 - f * 0.1;
                for side in [-1, 1] { sign("leaf", x + s * (0.5 + side * (0.5 - f * 0.02) - 0.17), y + s * (0.12 + f * 0.15), s * 0.34, s * far, c, side * (38 + f * 26)); }
            }
        }
        "butterfly_wings" => {
            for side in [-1, 1] {
                for e in [[0.5, 0.3, 0.44], [0.46, 0.66, 0.34]] {
                    oval(x + s * (0.5 + side * e[0] - e[2] / 2.0), y + s * (e[1] - e[2] / 2.0), s * e[2], s * e[2], worn_color("violet"));
                    plain_oval(x + s * (0.5 + side * (e[0] + 0.07) - e[2] * 0.2), y + s * (e[1] - e[2] * 0.2), s * e[2] * 0.4, s * e[2] * 0.4, worn_color("yellow"));
                }
            }
        }
        "cape" => worn_cone(x - s * 0.2, y + s * 0.12, s * 1.4, s * 0.86, worn_color("red")),
        "headphones" => ring(x - s * 0.01, y - s * 0.05, s * 1.02, s * 1.02, s * 0.07, worn_color("ink")),
        "shell" => worn_picture(name, x - s * 0.13, y - s * 0.02, s * 1.26, ""),
        "backpack" => worn_picture(name, x + s * 0.56, y + s * 0.3, s * 0.6, ""),
        "spikes" => { for i in 0..5 { let turn = -56 + i * 28; sign("leaf", x + s * (0.5 + sin(turn.to_float().to_radians()) * 0.44 - 0.1), y + s * (0.5 - cos(turn.to_float().to_radians()) * 0.5 - 0.14), s * 0.2, s * 0.3, worn_color("yellow"), turn); } }
        "curly_tail" | "fish_tail" | "fox_tail" | "puff_tail" | "lizard_tail" => worn_picture(name, x + s * 0.76, y + s * 0.46, s * 0.46, ""),
        _ => {}
    }
}

// And what's on its head and face, around its neck, or in its hand
fn worn_in_front(name, x, y, s) {
    switch name {
        "wings" | "bat_wings" | "butterfly_wings" | "cape" | "shell" | "spikes" | "curly_tail" | "fish_tail" | "fox_tail" | "puff_tail" | "lizard_tail" => {}
        "floppy_ears" => { for side in [-1, 1] { oval(x + s * (0.5 + side * 0.42 - 0.12), y + s * 0.02, s * 0.24, s * 0.5, worn_color("orange")); } }
        "backpack" => { for side in [-1, 1] { tube([[x + s * (0.5 + side * 0.26), y + s * 0.68], [x + s * (0.5 + side * 0.32), y + s * 0.8], [x + s * (0.5 + side * 0.36), y + s * 0.9]], s * 0.07, worn_color("orange")); } }
        "flower" | "sword" | "wand" | "shield" | "pickaxe" => worn_picture(name, x + s * 0.7, y + s * 0.4, s * 0.46, ""),
        "balloon" => worn_picture(name, x + s * 0.74, y + s * 0.02, s * 0.6, ""),
        "scarf" => {
            rect(x + s * 0.62, y + s * 0.76, s * 0.17, s * 0.27, s * 0.05, worn_color("red"));
            plain_rect(x + s * 0.63, y + s * 0.93, s * 0.15, s * 0.04, worn_color("white"));
            rect(x + s * 0.07, y + s * 0.72, s * 0.86, s * 0.14, s * 0.07, worn_color("red"));
        }
        "bow_tie" => worn_picture(name, x + s * 0.3, y + s * 0.64, s * 0.4, ""),
        "glasses" => worn_picture(name, x + s * 0.2, y + s * 0.15, s * 0.6, ""),
        "sunglasses" => worn_picture(name, x + s * 0.175, y + s * 0.11, s * 0.64, ""),
        "monocle" => worn_picture(name, x + s * 0.395, y + s * 0.24, s * 0.52, ""),
        "moustache" => worn_picture(name, x + s * 0.31, y + s * 0.44, s * 0.38, ""),
        "headphones" => {
            for e in [-0.06, 0.86] { rect(x + s * e, y + s * 0.34, s * 0.2, s * 0.32, s * 0.09, worn_color("blue")); }
        }
        _ => worn_picture(name, x + s * 0.27, y - s * 0.26, s * 0.46, "")
    }
}

// A pointed shape, for hats and capes
fn worn_cone(x, y, w, h, c) { sign("arrow", x + (w - h) / 2.0, y + (h - w) / 2.0, h, w, c, -90); }

fn worn_flower(x, y, s, c) {
    sign("flower", x, y, s, s, c);
    oval(x + s * 0.33, y + s * 0.33, s * 0.34, s * 0.34, if c == worn_color("yellow") { worn_color("orange") } else { worn_color("yellow") });
}
