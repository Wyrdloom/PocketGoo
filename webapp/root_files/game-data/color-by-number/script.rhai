// Color by Number: fill in every cell with its number's color. `drawing` is which picture, and `filled` the cells done.
// The numbers come from the picture's own list of colors. `stars` are a few cells, as row * 16 + column, whose paint splashes onto
// everything around with the same number.

fn start(puzzle) {
    // (The last one is a new picture every time)
    let drawing = if level().picture < 0 { make_level(1, puzzle.seed) } else { content("drawings")[level().picture] };
    let numbers = [];
    let letters = drawing.colors.keys();
    for row in drawing.rows { let line = []; for ch in row.to_chars() { line.push(letters.index_of("" + ch)); } numbers.push(line); }
    let cells = []; for i in 0..256 { cells.push(i); }
    #{ stars: shuffled(cells).extract(0, 8), rows: drawing.rows.len(), numbers: numbers, letters: letters, colors: drawing.colors, filled: table(16, 16, false), color: 0, left: 256, says: "" }
}

fn paint(n) { this.colors[this.letters[n]] }

// A box or an oval of one letter, in squares
fn block(rows, x, y, w, h, c) { for r in max(y, 0)..min(y + h, 16) { for i in max(x, 0)..min(x + w, 16) { rows[r][i] = c; } } rows }
fn blob(rows, x, y, w, h, c) {
    for r in 0..16 { for i in 0..16 { let a = (i + 0.5 - x) * 2.0 / w; let b = (r + 0.5 - y) * 2.0 / h; if a * a + b * b < 1.0 { rows[r][i] = c; } } }
    rows
}
// Small pictures: "#" is `c`, "o" is `d`, and a dot leaves what's there
fn stamp(rows, x, y, lines, c, d) {
    for r in 0..lines.len() { for i in 0..lines[r].len() { let ch = lines[r].sub_string(i, 1); let at = y + r; let to = x + i; if ch != "." && at >= 0 && at < 16 && to >= 0 && to < 16 { rows[at][to] = if ch == "#" { c } else if ch == "o" { d } else { ch }; } } }
    rows
}

// A new picture of one of these kinds, in colors that go together.
fn make(plan) {
    // (Two shades to a color: the first is the darker one)
    let pairs = shuffled([["g", "l"], ["n", "b"], ["r", "o"], ["o", "y"], ["p", "i"], ["r", "i"]]);
    let main = pairs[0];
    let day = random(3);
    let sky = ["b", "p", "n"][day];
    let rows = table(16, 16, sky);
    let ground = 12 + random(2);
    rows = block(rows, 0, ground, 16, 16 - ground, ["l", "o", "g"][random(3)]);
    switch plan.kind {
        // A goo, large, with a look of its own
        "goo" => {
            if main.contains(sky) { return (); }
            if plan.sun { rows = blob(rows, 14.5, 1.5, 5, 5, if day == 2 { "w" } else { "y" }); }
            let w = 10 + random(3);
            let top = 3 + random(2);
            rows = blob(rows, 8, top + w * 0.5, w, w, main[0]);
            rows = block(rows, 8 - w / 2, top + w / 2, w, 14 - top - w / 2, main[0]);
            // (Its light side, in the lighter shade)
            for r in 0..16 { for i in 0..5 { if rows[r][i] == main[0] && i < 8 - w / 2 + 2 && r > top + 1 && r < 12 { rows[r][i] = main[1]; } } }
            let wide = random(2);
            let side = random(2);
            for x in [4 + (1 - wide), 9 + wide] { rows = block(rows, x, top + 3, 2, 3, "w"); rows = block(rows, x + side, top + 4, 1, 2, "k"); }
            rows = stamp(rows, 5, top + 7, [["#....#", ".####."], ["######", ".oooo."], ["..##..", "..##.."], [".####.", "......"]][random(4)], "k", "r");
            if plan.hat == "crown" { rows = stamp(rows, 5, top - 3, ["#.##.#", "######", "######"], "y", "y"); }
            else if plan.hat == "flower" { rows = stamp(rows, 9, top - 2, [".#.", "#o#", ".#."], if main[0] == "r" { "w" } else { "r" }, "y"); }
            else if plan.hat == "cap" { rows = stamp(rows, 4, top - 2, ["..####..", ".######.", "########"], if main[0] == "n" { "r" } else { "n" }, "w"); }
        }
        // Hills or mountains, with the sun or a moon, and a house, a tree, or a small goo in front
        "land" => {
            let y = 2 + random(3);
            rows = blob(rows, 3.5 + random(10), y + 0.5, 5, 5, if day == 2 { "w" } else { "y" });
            if random(2) == 0 {
                for hill in 0..2 { let x = 2 + hill * 8 + random(5); let high = 5 + random(4); for r in 0..high { let c = if r < 2 { "w" } else if hill == 0 { "n" } else { "k" }; if c == sky { c = "p"; } rows = block(rows, x - r, ground - high + r, r * 2 + 1, 1, c); } }
            } else { rows = blob(rows, random(5), ground + 1, 13, 9, "g"); rows = blob(rows, 11 + random(4), ground + 2, 13, 8, "l"); rows = block(rows, 0, ground + 1, 16, 15 - ground, "o"); }
            let x = 1 + random(4);
            if random(2) == 0 { rows = stamp(rows, x, ground - 5, ["...#...", "..###..", ".#####.", ".ooooo.", ".oknoo.", ".okkoo."], "r", "w"); } else { rows = stamp(rows, x, ground - 5, [".###.", "#####", "#####", ".###.", "..o..", "..o.."], "g", "k"); }
            rows = stamp(rows, 9 + random(2), ground - 4 + random(2), [".####.", "######", "#wkwk#", "#wkwk#", "######"], if main[0] == "g" { "p" } else { main[0] }, "w");
        }
        // Under water
        "sea" => {
            rows = table(16, 16, "b");
            for r in 9..16 { for i in 0..16 { rows[r][i] = "n"; } }
            rows = block(rows, 0, 14, 16, 2, "y");
            if main[0] == "n" { return (); }
            for i in 0..2 { let x = 1 + i * 12 + random(3); let high = 4 + random(4); for r in 0..high { rows = block(rows, x + (r / 2) % 2, 14 - r, 1, 1, "g"); } }
            let fish = [["......##....", "....######..", "#..#oo##w##.", "##.#oo##k###", "###.oo######", "##.#oo#####.", "#..#oo####..", ".....###...."], [".....###....", "#..#######..", "####o#o#wk#.", "####o#o#####", "####o#o####.", "#..#######..", ".....###...."]][random(2)];
            rows = stamp(rows, 1 + random(3), 2 + random(5), fish, main[0], main[1]);
            for i in 0..2 + random(3) { rows[random(3)][random(16)] = "w"; }
        }
        // A flower in a pot, or a few on a lawn
        "flower" => {
            if main.contains(sky) { return (); }
            let many = 1 + random(2) * 2;
            let bloom = if many == 1 { [".##.##.", "#######", "##ooo##", ".#ooo#.", "##ooo##", "#######", ".##.##."] } else { [".#.#.", "##o##", ".ooo.", "##o##", ".#.#."] };
            for i in 0..many {
                let c = pairs[i];
                let heart = if c.contains("y") { "k" } else { "y" };
                let x = if many == 1 { 4 } else { i * 5 + random(2) };
                let y = if many == 1 { 1 } else { 2 + random(4) };
                let size = bloom.len();
                rows = block(rows, x + size / 2, y + size, 1, 16 - y - size, "g");
                rows = block(rows, x + size / 2 + 1, y + size + 1 + random(2), 2, 1, "g");
                rows = stamp(rows, x, y, bloom, if c[0] == sky { c[1] } else { c[0] }, heart);
            }
            if many == 1 { rows = stamp(rows, 4, 12, ["#######", ".#####.", ".#####.", "..###.."], if main[0] == "r" { "n" } else { "r" }, "w"); }
        }
        // A quilt: a corner drawn at random, the same in all four
        _ => {
            let own = [main[0], main[1], pairs[1][0], pairs[2][1], "w"];
            let seen = [];
            for c in own { if !seen.contains(c) { seen.push(c); } }
            let turn = random(3);
            let wide = 2 + random(2);
            for r in 0..8 { for i in 0..8 {
                let far = if turn == 0 { r + i } else if turn == 1 { max(r, i) } else { abs(r - i) + min(r, i) / 2 };
                let c = seen[(far / wide) % seen.len()];
                if (r * i + r + i) % (5 + turn) == 0 { c = seen[(far / wide + 2) % seen.len()]; }
                for at in [[7 - r, 7 - i], [7 - r, 8 + i], [8 + r, 7 - i], [8 + r, 8 + i]] { rows[at[0]][at[1]] = c; }
            } }
        }
    }
    let colors = #{};
    let all = content("paints");
    let text = [];
    for row in rows { let line = ""; for c in row { line += c; colors[c] = all[c]; } text.push(line); }
    if colors.len() < 4 { return (); }
    #{ rows: text, colors: colors }
}

fn color_name(n) { content("color_names")[this.letters[n]] }

fn swatch(n) { swatch_at(n, this.letters.len()) }

fn swatch_at(n, count) {
    let across = max((count + 1) / 2, 4);
    let w = 0.98 / across;
    #{ x: 0.01 + (n % across) * w, y: 1.01 + (n / across) * 0.14, w: w, h: 0.135 }
}

fn waiting(n) { let count = 0; for r in 0..16 { for c in 0..16 { if this.numbers[r][c] == n && !this.filled[r][c] { count += 1; } } } count }

fn spots() {
    let list = [];
    for n in 0..this.letters.len() { let b = this.swatch(n); list.push(#{ id: "" + n, x: b.x, y: b.y, w: b.w, h: b.h, label: "Color " + (n + 1) + ", " + this.color_name(n).to_lower() + ", " + this.waiting(n) + " left" + (if this.color == n { ", chosen" } else { "" }) }); }
    list
}

fn on_spot(id) { this.color = parse_int(id); "keep" }

fn on_key(key) {
    if !["1", "2", "3", "4", "5", "6", "7", "8", "9"].contains(key) || parse_int(key) > this.letters.len() { return false; }
    this.color = parse_int(key) - 1;
    "keep"
}

fn fill(row, col) {
    if this.filled[row][col] || this.numbers[row][col] != this.color { return false; }
    this.filled[row][col] = true;
    this.left -= 1;
    if (this.stars ?? []).contains(row * 16 + col) {
        let n = 0;
        for r in max(row - 3, 0)..min(row + 4, 16) { for c in max(col - 3, 0)..min(col + 4, 16) {
            if !this.filled[r][c] && this.numbers[r][c] == this.color && distance(r, c, row, col) < 3.3 { this.filled[r][c] = true; this.left -= 1; n += 1; }
        } }
        let b = cell(row, col);
        burst(b.x + b.w / 2, b.y + b.h / 2, this.paint(this.color), 40);
        if n > 0 { rise("Splash!", limit(b.x, 0.2, 0.8), max(b.y - 0.03, 0.08), 0.08, "ink"); }
        sound("splash");
    }
    sound("fill");
    // On to the next color when this one is done.
    if this.waiting(this.color) == 0 {
        let b = swatch_at(this.color, this.letters.len());
        burst(b.x + b.w / 2, b.y + b.h / 2, this.paint(this.color), 18);
        sound("done");
        for turn in 1..this.letters.len() {
            let n = (this.color + turn) % this.letters.len();
            if this.waiting(n) > 0 { this.color = n; break; }
        }
    }
    true
}

fn on_tap(row, col) {
    // (Cells are small for a thumb, so a tap on a filled one goes to one beside it that's still to fill)
    if this.filled[row][col] {
        for at in [[0, -1], [0, 1], [-1, 0], [1, 0], [-1, -1], [-1, 1], [1, -1], [1, 1]] {
            let r = row + at[0]; let c = col + at[1];
            if r >= 0 && c >= 0 && r < 16 && c < 16 && this.fill(r, c) { return true; }
        }
        return false;
    }
    if !this.filled[row][col] && this.numbers[row][col] != this.color {
        // Pressing another number picks up its color.
        this.color = this.numbers[row][col];
        return "keep";
    }
    this.fill(row, col)
}

fn on_drag(row, col, first) { this.fill(row, col) }

fn on_frame(seconds) { if !demo() { return false; } this.demo_frame(seconds); true }

fn finished() { this.left == 0 && !demo() }

fn status() { "Color " + (this.color + 1) + ", " + this.color_name(this.color).to_lower() + ". Cells left: " + this.left }

fn describe(row, col) { "Number " + (this.numbers[row][col] + 1) + (if this.filled[row][col] { ", filled" } else { "" }) }

fn draw() {
    let stars = this.stars ?? [];
    let starry = table(16, 16, false); for at in stars { starry[at / 16][at % 16] = true; }
    let done = this.left == 0;
    for r in 0..16 {
        for c in 0..16 {
            let b = cell(r, c);
            let n = this.numbers[r][c];
            // (A finished picture has a wave running over it)
            if this.filled[r][c] { let g = min(grow("f" + (r * 16 + c)), 1.0) * (if done { 1.0 - max(wave(1.2, (r + c) * -0.22) - 0.75, 0.0) * 1.1 } else { 1.0 }); rect(b.x + b.w * (1.0 - g) / 2, b.y + b.h * (1.0 - g) / 2, b.w * g, b.h * g, b.w * 0.16, this.paint(n)); } else {
                if n == this.color { plain_rect(b.x, b.y, b.w, b.h, "near"); }
                if starry[r][c] { let k = b.w * 1.05; sign("star", b.x + (b.w - k) / 2, b.y + (b.h - k) / 2, k, k, "star"); }
                text(n + 1, b.x + b.w / 2, b.y + b.h * 0.52, 0.034, if n == this.color { "ink" } else { "faint" });
            }
        }
    }
    if this.left > 0 { grid_lines(); }
    // The last few of a color are easy to miss, so they get a ring
    if !demo() && this.left > 0 && this.waiting(this.color) < 4 {
        for r in 0..16 { for c in 0..16 { if this.numbers[r][c] == this.color && !this.filled[r][c] { let b = cell(r, c); ring(b.x - b.w * 0.35, b.y - b.h * 0.35, b.w * 1.7, b.h * 1.7, 0.012, "chosen"); } } }
    }
    for n in 0..this.letters.len() {
        let b = this.swatch(n);
        let done = this.waiting(n) == 0;
        // A goo of each color, wearing its number
        goo(#{ name: "paint" + n, x: b.x + 0.012, y: b.y + 0.008, w: b.w - 0.024, h: b.h - 0.014, color: this.paint(n), mood: if done { "joy" } else if n == this.color { "surprised" } else { "happy" }, face: 0.5, clear: 0.1 });
        let y = b.y + b.h * 0.7;
        plain_oval(b.x + b.w / 2 - 0.031, y - 0.031, 0.062, 0.062, "#fffdf7e8");
        if done { sign("check", b.x + b.w / 2 - 0.024, y - 0.024, 0.048, 0.048, "good"); } else { text(n + 1, b.x + b.w / 2, y + 0.002, 0.046, "ink"); }
        if n == this.color { frame(b.x + 0.002, b.y + 0.004, b.w - 0.004, b.h - 0.008, 0.024, 0.01, "chosen"); }
    }
    if demo() { this.demo_marks(); }
}

/* ---- A demo: one color after another, in strokes ---- */
fn demo_tour() { [2, 5, 1, 5, 4, 5, 3, 5, 0, 5] }
fn demo_frame(seconds) {
    if this.demo_waits(seconds) { return; }
    if this.left == 0 { this.demo_ends("What a picture!"); return; }
    let color = this.color;
    if this.auto.color != color { this.auto.color = color; this.auto.wait = 0.6; return; }
    // The nearest cell of this color, going along its row first
    let from = this.auto.aim ?? [0, 0]; let best = ();
    for r in 0..16 { for c in 0..16 {
        if this.numbers[r][c] != color || this.filled[r][c] { continue; }
        let far = abs(r - from[0]) * 1.5 + abs(c - from[1]);
        if best == () || far < best[0] { best = [far, r, c]; }
    } }
    this.auto.aim = [best[1], best[2]];
    this.fill(best[1], best[2]);
    this.auto.wait = 0.05 + min(best[0], 8.0) * 0.02;
}
// Its brush, wet with the color, and how it went
fn demo_marks() {
    if this.auto != () && this.auto.aim != () && this.left > 0 {
        let b = cell(this.auto.aim[0], this.auto.aim[1]);
        let x = glide("brush x", b.x + b.w * 0.5); let y = glide("brush y", b.y + b.h * 0.5);
        draw_brush(x, y, this.paint(this.color));
    }
    this.demo_banner(0.45);
}
