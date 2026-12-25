// Block Count. `q.pile` has how many blocks each stack has, from the back to the front. `q.fill` asks how many more would
// fill the crate they're in, which is as high as the highest stack.

/* ---- Ten questions, as every quiz has them. ask() makes `q`, with its `options`, the `answer` among them, and `why` ---- */

fn start(puzzle) { quiz_start() }
// On a phone held sideways: the blocks (where only the scene shows), and beside them how it goes, the answers, and the question
fn sideways() { if this.done { () } else { [[0.0, 9.0, 1.0, 0.86], [0.02, 0.02, 0.96, 0.2], [0.03, 1.05, 0.94, 0.18], [0.02, 1.255, 0.96, 0.225]] } }
fn spots() { this.quiz_spots() }
fn on_key(key) { this.quiz_key(key) }
fn on_spot(id) { this.quiz_spot(id) }
fn on_frame(seconds) { this.quiz_frame(seconds) }
fn next_press() { this.quiz_demo() }
fn finished() { this.quiz_end() }
fn status() { this.quiz_status() }

fn quiz_boxes() { [[0.04, 1.06, 0.215, 0.16], [0.275, 1.06, 0.215, 0.16], [0.51, 1.06, 0.215, 0.16], [0.745, 1.06, 0.215, 0.16]] }

// The goo that asks, with a hard hat. It watches the question, and minds how you do
fn host(x, y, s, mood) {
    goo(#{ name: "host", x: x, y: y, size: s, color: "#4fb8e8", mood: mood, look_x: 0.5, look_y: 0.5, loose: 0.5 });
    // Its hard hat
    oval(x + s * 0.17, y - s * 0.17, s * 0.66, s * 0.5, "#ffc62e");
    rect(x + s * 0.43, y - s * 0.2, s * 0.14, s * 0.3, s * 0.06, "#ffe08a");
    rect(x + s * 0.08, y + s * 0.07, s * 0.84, s * 0.1, s * 0.05, "#f0a818");
}

// Seen from above one corner. `across` and `up` are how far from the middle of the view, with the whole view 10 wide
// How wide the view is in the scene, and how far the blocks move across and up: with the parts side by side they're larger, in theirs
fn aim() {
    let part = shown_part(0); if part == () { return [10.0, 0.0, 0.0]; }
    let wide = 10.0 / part[2];
    [wide, (part[0] + part[2] / 2.0 - 0.5) * wide, (0.75 - part[1] - part[3] / 2.0) * wide - 1.5]
}
fn look() { camera_flat(20.0, 17.0, 20.0, 0.0, 0.0, 0.0, aim()[0]); }
fn place(across, up) {
    let r = 0.7071068;
    let h = 28.2842712;
    let l = 33.0;
    // The view's own right and up, as directions in the scene
    [across * r - up * r * 17.0 / l, up * h / l, -across * r - up * r * 17.0 / l]
}

/* ---- Piles are rows of how high each stack is. Larger rows and columns are closer ---- */

fn ask(hard, at) {
    let wide = [2, 3, 3][hard] + (if at > 4 && hard != 1 { 1 } else { 0 });
    let high = [3, 3, 5][hard];
    for tries in 0..400 {
        let pile = [];
        let sum = 0;
        for r in 0..wide { let row = []; for c in 0..wide {
            // Lower toward the front, so that every top can be seen
            let most = high;
            if r > 0 { most = min(most, pile[r - 1][c] + (if random(5) == 0 { 1 } else { 0 })); }
            if c > 0 { most = min(most, row[c - 1] + (if random(5) == 0 { 1 } else { 0 })); }
            let h = max(most - random(if hard == 2 { 3 } else { 2 }), 0);
            row.push(h); sum += h;
        } pile.push(row); }
        if sum < [4, 9, 14][hard] + at / 3 || !seen_tops(pile) { continue; }
        // Every third one on medium and hard asks what's missing
        let tall = 0; for row in pile { for h in row { tall = max(tall, h); } }
        let fill = hard > 0 && at % 3 == 2;
        let whole = wide * wide * tall;
        let right = if fill { whole - sum } else { sum };
        if fill && (right < 3 || right > 24) { continue; }
        let options = [right];
        for n in shuffled([right - 1, right + 1, right - 2, right + 2, right + 3]) { if options.len() < 4 && n > 1 { options.push(n); } }
        options.sort();
        return #{ pile: pile, high: high, options: options, answer: options.index_of(right), fill: fill, tall: tall, show: 1.2 + 0.45 * tall,
            why: if fill { "The crate holds " + whole + ", and " + sum + " are in it." } else { "There are " + sum + ". The numbers show each stack." },
            nudge: if fill { "The whole crate holds " + wide + " × " + wide + " × " + tall + "." } else { "There are " + layer(pile, 0) + " in the bottom layer." }, key: "" + fill + pile };
    }
    throw "No pile could be made";
}

// How many blocks are in a layer, from 0 at the bottom
fn layer(pile, k) { let n = 0; for row in pile { for h in row { if h > k { n += 1; } } } n }

// Whether every stack's top shows, or at least half of it
fn seen_tops(pile) {
    let n = pile.len();
    for r in 0..n { for c in 0..n {
        let h = pile[r][c];
        let left = 2;
        for a in 0..n - r { for b in 0..n - c {
            if a + b == 0 { continue; }
            let over = pile[r + a][c + b] - h - min(a, b);
            if over <= 0 { continue; }
            // One step taller, right beside it, covers half
            if a + b == 1 && over == 1 { left -= 1; } else { left = 0; }
        } }
        if left < 1 { return false; }
    } }
    true
}

fn quiz_name(n, i) { counted(n, "block") }
fn quiz_says(q) { let said = if q.fill == true { "How many more blocks fill the crate, " + q.tall + " high? From the back, " } else { "How many blocks? From the back, " }; let first = true; for row in q.pile { said += (if first { "" } else { "; " }); first = false; for c in 0..row.len() { said += (if c > 0 { ", " } else { "" }) + row[c]; } } said + " high." }

fn draw() {
    if this.quiz_top() { return; }
    look();
    let q = this.q;
    let n = q.pile.len();
    let size = min(6.6 / (n * 1.42), 7.4 / (n * 0.86 + q.high * 0.86));
    let apart = if q.fill == true || this.picked < 0 { 0.0 } else { quiz_ease(min(this.quiz_shown() / 0.4, 1.0)) * size * 0.32 };
    // (It makes room above for the layers as they come apart)
    let to = aim(); let at = place(to[1], to[2] + 1.55 - q.high * size * 0.3 - apart * (q.high - 1) * 0.9);
    solid_block(#{ x: at[0], y: at[1] - 0.12, z: at[2], w: n * size + 0.5, h: 0.24, d: n * size + 0.5, round: 0.08, color: fade("board", 0.6), look: "jelly" });
    let tops = [];
    let fill = q.fill == true;
    if fill {
        // The crate: a post at each corner, and a rim
        let side = n * size / 2 + 0.06; let up = q.tall * size;
        for a in [-1, 1] { for b in [-1, 1] { solid_block(#{ x: at[0] + a * side, y: at[1] + up / 2, z: at[2] + b * side, w: 0.07, h: up, d: 0.07, color: "light" }); } }
        for a in [-1, 1] { solid_block(#{ x: at[0], y: at[1] + up, z: at[2] + a * side, w: side * 2, h: 0.07, d: 0.07, color: "light" }); solid_block(#{ x: at[0] + a * side, y: at[1] + up, z: at[2], w: 0.07, h: 0.07, d: side * 2, color: "light" }); }
    }
    // Once it's answered, the layers come apart and are counted from the bottom, or the crate fills up
    let shown = if this.picked < 0 { 0.0 } else { this.quiz_shown() };
    let counted = if shown <= 0.0 { 0 } else { min((shown / 0.45).to_int(), q.tall ?? 0) };
    for r in 0..n { for c in 0..n {
        let x = at[0] + (c - (n - 1) / 2.0) * size;
        let z = at[2] + (r - (n - 1) / 2.0) * size;
        for k in 0..q.pile[r][c] { solid_block(#{ x: x, y: at[1] + (k + 0.5) * size + k * apart, z: z, w: size * 0.975, h: size * 0.975, d: size * 0.975, round: size * 0.06, color: ["block", "block2", "block3"][k % 3] }); }
        if fill { for k in q.pile[r][c]..counted { solid_block(#{ x: x, y: at[1] + (k + 0.5) * size, z: z, w: size * 0.8, h: size * 0.8, d: size * 0.8, round: size * 0.16, color: "star" }); } }
        if this.picked >= 0 && !fill && q.pile[r][c] > 0 { let p = on_screen(x, at[1] + q.pile[r][c] * size + (q.pile[r][c] - 1) * apart, z); tops.push([p.x, p.y, q.pile[r][c]]); }
    } }
    for t in tops { plain_oval(t[0] - 0.032, t[1] - 0.032, 0.064, 0.064, "shade"); text("" + t[2], t[0], t[1] + 0.002, 0.046, "light"); }
    if counted > 0 {
        let words = ""; let sum = 0;
        for k in 0..counted { let m = if fill { n * n - layer(q.pile, k) } else { layer(q.pile, k) }; sum += m; words += (if k > 0 { " + " } else { "" }) + m; }
        if counted > 1 { words += " = " + sum; }
        badge(words, 0.2, 0.125, 0.6);
    } else if fill { badge("Fill the crate", 0.27, 0.125, 0.46); }
    this.quiz_cards();
    this.quiz_host(if fill { "How many more blocks fill the crate?" } else { "How many blocks are there?" });
    let b = quiz_boxes();
    for i in 0..4 { text("" + q.options[i], b[i][0] + b[i][2] / 2, b[i][1] + b[i][3] / 2 + 0.004, 0.095, "ink"); }
    this.quiz_outs();
}
