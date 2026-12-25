// Cage Sums: Sudoku with cages that add up. A level is how many squares are in a row, the answer, and after `-` a letter for
// each square's cage. What a digit does when it's put down, taken out, or noted is shared with Sudoku (`digits_...`).
// `cage` is each square's cage, counted from the top left row by row, `cages` the squares of each, `sums` what they add up
// to, and `regions` the squares of the rows, then the columns, and then the boxes. `dial` is the button the arrows are at
// (0 for the first, `size` for Notes), or -1 while they move over the board. For the drawing, `hue` is each cage's color, `joins`
// what each square hangs together with (1 the next one, 2 the one below, 4 all four), and `states` and `twice` what's right and wrong.

fn theme() { #{ button: "#e8518f", good: "#2f9e55", star: "#ffd23f", path: "#f3dcff", panel: "#fffffff4", shade: "#1d1448d8" } }
fn journey() { #{ pages: content("halls").map(|s| s.name), each: 10, wild: "Vault", more: "To the vaults" } }
fn hall_now() { let all = content("halls"); if this.on_map() { all[this.trek.page] } else { let n = this.trek.level; all[if n > trek_last() || n == 0 { this.setup % 4 } else { trek_page(n) }] } }

fn start(puzzle) {
    let game = new_logic();
    game.cage = []; game.cages = []; game.sums = []; game.regions = []; game.high = 1; game.wide = 1; game.hue = []; game.joins = []; game.twice = []; game.states = []; game.dial = -1;
    game.begin(1); game.trek.screen = "map"; game.talk = []; game.told = []; game.tell("start");
    game
}

/* ---- The board ---- */

// Seen from its other side, or with every digit counted from the top down (a 1 for a 9), it's another board that's as hard
fn set_up(text, way) {
    let n = parse_int(text.sub_string(0, 1)); let two = text.sub_string(1).split("-"); let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz";
    let solution = table(n, n, 0); let cage = []; for i in 0..n * n { cage.push(0); }
    for i in 0..n * n {
        let at = logic_turned(i % n, i / n, n, n, way % 4); let d = parse_int(two[0].sub_string(i, 1));
        solution[at[1]][at[0]] = if way >= 4 { n + 1 - d } else { d }; cage[at[1] * n + at[0]] = letters.index_of(two[1].sub_string(i, 1));
    }
    let kept = this.hints; let digits = digits_start(#{ rows: n, givens: table(n, n, 0), solution: solution });
    for k in digits.keys() { this[k] = digits[k]; }
    this.hints = kept; this.dial = -1;
    this.high = if n == 9 { 3 } else { 2 }; this.wide = if n == 4 { 2 } else { 3 };
    this.cage = cage; this.cages = []; this.sums = []; this.regions = [];
    for i in 0..n * n { while this.cages.len() <= cage[i] { this.cages.push([]); this.sums.push(0); } }
    for i in 0..n * 3 { this.regions.push([]); }
    for i in 0..n * n {
        this.cages[cage[i]].push(i); this.sums[cage[i]] += solution[i / n][i % n];
        for r in this.around(i) { this.regions[r].push(i); }
    }
    this.joins = []; this.hue = this.hues();
    for i in 0..n * n {
        let right = i % n + 1 < n && cage[i + 1] == cage[i]; let down = i / n + 1 < n && cage[i + n] == cage[i];
        this.joins.push((if right { 1 } else { 0 }) + (if down { 2 } else { 0 }) + if right && down && cage[i + n + 1] == cage[i] { 4 } else { 0 });
    }
    this.check();
}
// What's right and wrong now, for the drawing
fn check() { this.twice = this.find_twice(); this.states = []; for k in 0..this.cages.len() { this.states.push(this.cage_state(k)); } }
fn around(i) { let n = this.size; let r = i / n; let c = i % n; [r, n + c, n * 2 + r / this.high * this.high + c / this.wide] }
fn is_done() { this.digits == this.solution }
fn sees(i, j) { if this.cage[i] == this.cage[j] { return true; } let a = this.around(i); let b = this.around(j); a[0] == b[0] || a[1] == b[1] || a[2] == b[2] }

// A digit put down, which can't be anywhere it sees any more: its row, column, box, and cage
fn digits_place(row, col, digit) {
    sound("place");
    this.digits[row][col] = digit; this.notes[row][col] = [];
    let n = this.size; let i = row * n + col;
    for j in 0..n * n { let at = this.notes[j / n][j % n].index_of(digit); if at >= 0 && this.sees(i, j) { this.notes[j / n][j % n].remove(at); } }
}
// A step is every square it changed, as [row, column, the digit before, the notes before]
fn enter(id) {
    let digits = this.digits; let notes = this.notes;
    if this.digits_button(id) != true { return false; }
    this.keep(digits, notes, id != "clear" && !this.noting);
    true
}
fn keep(digits, notes, cheers) {
    let was = []; let n = this.size;
    for r in 0..n { for c in 0..n { if digits[r][c] != this.digits[r][c] || notes[r][c] != this.notes[r][c] { was.push([r, c, digits[r][c], notes[r][c]]); } } }
    this.past.push(was);
    this.check();
    let k = this.cage[this.row * n + this.col];
    if cheers && this.digits[this.row][this.col] != 0 && this.states[k] == "right" { sound("glad"); let at = this.place(); burst(at[0] + (this.col + 0.5) * at[2], at[1] + (this.row + 0.5) * at[2], "star", 9); }
    this.says_time = 0.0; this.logic_after();
}
fn take_back(step) { for one in step { this.digits[one[0]][one[1]] = one[2]; this.notes[one[0]][one[1]] = one[3]; } if step.len() > 0 { this.row = step[0][0]; this.col = step[0][1]; for one in step { if one[2] != this.digits[one[0]][one[1]] { this.row = one[0]; this.col = one[1]; } } } this.check(); }
fn do_step(tip) {
    let i = tip.set[0][0]; let digits = this.digits; let notes = this.notes;
    this.row = i / this.size; this.col = i % this.size;
    if tip.why == "mistake" { this.digits[this.row][this.col] = 0; sound("back"); } else { this.digits_place(this.row, this.col, tip.set[0][1]); }
    this.keep(digits, notes, tip.why != "mistake");
}

// How a cage is: open, right, or wrong
fn cage_state(k) {
    let sum = 0; let empty = 0; let n = this.size; let seen = [];
    for i in this.cages[k] { let d = this.digits[i / n][i % n]; if d == 0 { empty += 1; } else if seen.contains(d) { return "wrong"; } else { seen.push(d); sum += d; } }
    if empty == 0 { if sum == this.sums[k] { "right" } else { "wrong" } } else if sum >= this.sums[k] { "wrong" } else { "open" }
}
// Digits that are twice in a row, a column, or a box
fn find_twice() {
    let n = this.size; let all = []; for i in 0..n * n { all.push(false); }
    for region in this.regions { let first = [-1, -1, -1, -1, -1, -1, -1, -1, -1, -1]; for i in region { let d = this.digits[i / n][i % n]; if d == 0 { continue; } if first[d] >= 0 { all[i] = true; all[first[d]] = true; } else { first[d] = i; } } }
    all
}

/* ---- Hints: the easiest step there is, and why ---- */
// What a square may be is a number with a bit for each digit.

fn flat() { let all = []; for row in this.digits { all += row; } all }
fn empties(cells, set) { cells.filter(|i| set[i] == 0) }
fn held_in(cells, set) { let sum = 0; for i in cells { sum += set[i]; } sum }
fn one_bit(bits) { bits > 0 && (bits & (bits - 1)) == 0 }
fn digit_of(bits) { let d = 0; while bits > 1 { bits = bits >> 1; d += 1; } d }
fn region_name(r) { let n = this.size; if r < n { "row" } else if r < n * 2 { "column" } else { "box" } }

// Every way to give the squares from `i` on different digits that add up to `rest`. `this.from` is what each may be, `may`
// what works, and `must` the digits that are in every way
fn add_up(i, rest, used) {
    if i == this.from.len() - 1 {
        if rest < 1 || rest > 9 { return false; }
        let bit = 1 << rest; if (this.from[i] & bit) == 0 || (used & bit) != 0 { return false; }
        this.may[i] = this.may[i] | bit; this.must = this.must & (used | bit);
        return true;
    }
    let any = false; let can = this.from[i];
    for d in 1..10 { if d >= rest { break; } let bit = 1 << d; if (can & bit) != 0 && (used & bit) == 0 && this.add_up(i + 1, rest - d, used | bit) { this.may[i] = this.may[i] | bit; any = true; } }
    any
}
fn fit(k, set, free) {
    let cells = empties(this.cages[k], set); let out = #{ from: [], may: [], must: 1023, cells: cells };
    if cells.len() == 0 { return out; }
    for i in cells { out.from.push(free[i]); out.may.push(0); }
    out.add_up(0, this.sums[k] - held_in(this.cages[k], set), 0);
    out
}
fn places(may, region, d) { let bit = 1 << d; this.regions[region].filter(|i| (may[i] & bit) != 0) }

fn find_step() {
    let n = this.size; let set = this.flat(); let total = n * (n + 1) / 2;
    for i in 0..n * n { if set[i] != 0 && set[i] != this.solution[i / n][i % n] { return #{ why: "mistake", says: "This " + set[i] + " can't be right, or the rest won't work out. Take it out?", set: [[i, 0]], look: [], region: -1 }; } }
    // 1. The last square of a cage
    for k in 0..this.cages.len() {
        let left = empties(this.cages[k], set); if left.len() != 1 { continue; }
        let rest = this.sums[k] - held_in(this.cages[k], set);
        return #{ why: "cage", says: if this.cages[k].len() == 1 { "A cage with one square: its sum says what's in it, " + rest + "." } else { "This cage has one square left, and needs " + rest + " more." }, set: [[left[0], rest]], look: this.cages[k], region: -1 };
    }
    // 2. The last square of a row, a column, or a box
    for r in 0..n * 3 { let left = empties(this.regions[r], set); if left.len() == 1 { let d = total - held_in(this.regions[r], set); return #{ why: "line", says: "This " + this.region_name(r) + " has one square left, and only the " + d + " is missing.", set: [[left[0], d]], look: [], region: r }; } }
    // 3. Only one digit fits, by what's around it and by its cage's sum
    let all = (1 << (n + 1)) - 2; let seen = this.regions.map(|cells| { let bits = 0; for i in cells { bits = bits | (1 << set[i]); } bits }); let caged = this.cages.map(|cells| { let bits = 0; for i in cells { bits = bits | (1 << set[i]); } bits });
    let free = []; for i in 0..n * n { if set[i] != 0 { free.push(0); continue; } let bits = caged[this.cage[i]]; for r in this.around(i) { bits = bits | seen[r]; } free.push(all - (all & bits)); }
    let may = free; let must = [];
    for k in 0..this.cages.len() { let fit = this.fit(k, set, free); for j in 0..fit.cells.len() { may[fit.cells[j]] = fit.may[j]; } must.push(fit.must); }
    for i in 0..n * n {
        if !one_bit(may[i]) { continue; }
        let k = this.cage[i]; let left = empties(this.cages[k], set).len(); let d = digit_of(may[i]);
        return #{ why: "only", says: if one_bit(free[i]) { "Look along this square's row, column, box, and cage. Only the " + d + " isn't there yet." } else { "This cage needs " + (this.sums[k] - held_in(this.cages[k], set)) + " from " + counted(left, "square") + ". With what's around this one, only " + d + " works here." }, set: [[i, d]], look: this.cages[k], region: -1 };
    }
    // 4. A region can only have a digit in one place
    for r in 0..n * 3 { for d in 1..=n { let has = this.places(may, r, d); if has.len() == 1 { return #{ why: "place", says: "This " + this.region_name(r) + " needs a " + d + ". By the numbers around and the cages' sums, it only fits here.", set: [[has[0], d]], look: [], region: r }; } } }
    // 5. All of a region but one square is in whole cages, or its cages reach out of it by one square
    for r in 0..n * 3 {
        let region = this.regions[r]; let cages = []; for i in region { let k = this.cage[i]; if !cages.contains(k) { cages.push(k); } }
        let sums = 0; let whole = 0; let left = []; let out = [];
        for k in cages { let outside = this.cages[k].filter(|i| !region.contains(i)); sums += this.sums[k]; if outside.len() == 0 { whole += this.sums[k]; } else { out += outside; left += this.cages[k].filter(|i| region.contains(i)); } }
        let name = this.region_name(r); let one = empties(left, set);
        if one.len() == 1 { let d = total - whole - held_in(left, set); return #{ why: "total", says: "Every " + name + " adds up to " + total + ". This one makes " + (total - d) + " without this square, so it's " + d + ".", set: [[one[0], d]], look: [], region: r }; }
        one = empties(out, set);
        if one.len() == 1 { let most = sums - held_in(out, set); return #{ why: "total", says: "Every " + name + " adds up to " + total + ". With this square outside, this one's cages make " + most + ". So it's " + (most - total) + ".", set: [[one[0], most - total]], look: [], region: r }; }
    }
    // 6. Some squares must have a digit or two, so others in their region don't, and that settles one
    for r in 0..n * 3 { let region = this.regions[r]; for a in 0..n { let bits = may[region[a]]; let rest = bits & (bits - 1); if rest == 0 || !one_bit(rest) { continue; } for b in a + 1..n { if may[region[b]] == bits { let tip = this.without(set, may, [region[a], region[b]], bits, r); if tip != () { return tip; } } } } }
    for k in 0..this.cages.len() { if must[k] == 1023 || must[k] == 0 { continue; } for d in 1..=n { let bit = 1 << d; if (must[k] & bit) == 0 { continue; } let has = this.cages[k].filter(|i| (may[i] & bit) != 0); for r in this.around(has[0]) { if this.all_in(has, r) { let tip = this.without(set, may, has, bit, r); if tip != () { return tip; } } } } }
    for region in 0..n * 3 { for d in 1..=n { let has = this.places(may, region, d); if has.len() == 0 || has.len() > 3 { continue; } for r in this.around(has[0]) { if r != region && this.all_in(has, r) { let tip = this.without(set, may, has, 1 << d, r); if tip != () { return tip; } } } } }
    ()
}
fn all_in(cells, r) { let region = this.regions[r]; for i in cells { if !region.contains(i) { return false; } } true }
// What's settled once some digits are nowhere in a region but in the squares that must have them
fn without(set, may, has, bits, r) {
    let less = may; let cages = [];
    for i in this.regions[r] { if has.contains(i) || (less[i] & bits) == 0 { continue; } less[i] = less[i] - (less[i] & bits); let k = this.cage[i]; if !cages.contains(k) { cages.push(k); } }
    if cages.len() == 0 { return (); }
    let touched = [];
    for k in cages { let fit = this.fit(k, set, less); for j in 0..fit.cells.len() { less[fit.cells[j]] = fit.may[j]; touched.push(fit.cells[j]); } }
    let words = digit_of(bits & (0 - bits)); if !one_bit(bits) { words += " and the " + digit_of(bits); }
    words = "The ringed squares must have the " + words + " of this " + this.region_name(r) + ". ";
    for i in touched { if one_bit(less[i]) { let d = digit_of(less[i]); return #{ why: "pair", says: words + "Then only " + d + " works here.", set: [[i, d]], look: has, region: r }; } }
    for i in touched {
        let gone = may[i] - (may[i] & less[i]);
        for d in 1..=this.size { if (gone & (1 << d)) == 0 { continue; } for a in this.around(i) { let left = this.places(less, a, d); if left.len() == 1 { return #{ why: "pair", says: words + "Then this " + this.region_name(a) + "'s " + d + " only fits here.", set: [[left[0], d]], look: has, region: r }; } } }
    }
    ()
}

fn words_now() {
    let n = this.trek.level;
    if this.past.len() == 0 && n > 0 && n < 5 { return content("first")[n - 1]; }
    let i = this.row * this.size + this.col; let k = this.cage[i]; let set = this.flat(); let left = empties(this.cages[k], set).len(); let rest = this.sums[k] - held_in(this.cages[k], set);
    if this.twice[i] { return "There are two of these in a row, a column, or a box."; }
    let seen = []; for j in this.cages[k] { let d = set[j]; if d != 0 { if seen.contains(d) { return "This cage has a " + d + " twice."; } seen.push(d); } }
    if left == 0 { return if rest == 0 { "This cage adds up." } else if rest > 0 { "This cage is " + rest + " too low." } else { "This cage is " + (0 - rest) + " too high." }; }
    if rest <= 0 { "This cage has too much already." } else { "This cage needs " + rest + " more in " + left + if left == 1 { " square." } else { " squares." } }
}
fn host_joy() { "It all adds up. The whole choir is awake!" }

/* ---- What the player does ---- */

fn more_spots() {
    let all = []; let n = this.size; let w = 0.94 / n;
    for d in 1..=n { all.push(#{ id: "" + d, x: 0.03 + (d - 1) * w, y: 1.262, w: w, h: 0.17, label: "" + d + if this.left_of(d) > 0 { ", " + this.left_of(d) + " left" } else { ", all there" } }); }
    all
}
fn left_of(digit) { let left = this.size; for row in this.digits { for d in row { if d == digit { left -= 1; } } } left }
fn other_spot(id) {
    if id == "notes" { this.noting = !this.noting; sound("tap"); return true; }
    this.dial = -1; this.tip = ();
    if this.enter(id) { return true; }
    sound("no");
    true
}
// The top left corner of the board, and how large a square is
fn place() { [0.03, 0.302, 0.94 / this.size] }
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    let at = this.place(); let c = ((x - at[0]) / at[2]).floor().to_int(); let r = ((y - at[1]) / at[2]).floor().to_int();
    if r < 0 || c < 0 || r >= this.size || c >= this.size { return false; }
    this.row = r; this.col = c; this.dial = -1; this.says_time = 0.0; sound("tap");
    true
}
// Digits are typed, or chosen with Space and the arrows
fn board_key(key) {
    if key.len() == 1 && "123456789".contains(key) { return if parse_int(key) <= this.size { this.other_spot(key) } else { false }; }
    if key == "n" { return this.other_spot("notes"); }
    if key == "Backspace" || key == "Delete" { this.tip = (); if this.digits[this.row][this.col] == 0 && this.notes[this.row][this.col].len() == 0 { return true; } this.enter("clear"); sound("back"); return true; }
    let n = this.size; let way = key_way(key);
    if key == " " || key == "Enter" {
        if this.dial < 0 { this.dial = max(this.digits[this.row][this.col] - 1, 0); sound("tap"); return true; }
        if this.dial == n { return this.other_spot("notes"); }
        let dial = this.dial; this.other_spot("" + (dial + 1)); if this.noting && this.won == 0 { this.dial = dial; }
        return true;
    }
    if way < 0 { return false; }
    sound("tap");
    if this.dial >= 0 { if way == 0 || way == 2 { this.dial = -1; } else { this.dial = (this.dial + if way == 1 { 1 } else { n }) % (n + 1); } return true; }
    this.row = limit(this.row + [-1, 0, 1, 0][way], 0, n - 1); this.col = limit(this.col + [0, 1, 0, -1][way], 0, n - 1); this.says_time = 0.0;
    true
}
fn status() {
    if this.trek.screen != "play" { return ""; }
    let words = this.trek_name(); if this.won > 0 { return words; }
    if this.dial >= 0 { return words + ". " + if this.dial == this.size { "Notes" } else { "Number " + (this.dial + 1) }; }
    let d = this.digits[this.row][this.col]; let notes = this.notes[this.row][this.col]; let i = this.row * this.size + this.col;
    words + ". Row " + (this.row + 1) + ", column " + (this.col + 1) + ": " + (if d > 0 { "" + d } else if notes.len() > 0 { "notes " + notes } else { "empty" }) + ". Its cage adds up to " + this.sums[this.cage[i]] + " in " + this.cages[this.cage[i]].len() + if this.noting { ". Notes are on" } else { "" }
}
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Cage Sums: added up " + n + if n == 1 { " board" } else { " boards" } + ", " + counted(this.trek_total(), "star") } }

/* ---- What a demo does ---- */
fn watch_start() { this.trek_away(); }
fn next_press() { this.logic_demo() }
fn step_press(tip) {
    let i = tip.set[0][0]; let at = this.place(); let n = this.size;
    if this.row * n + this.col == i { ["spot", "" + tip.set[0][1]] } else { ["press", at[0] + (i % n + 0.5) * at[2], at[1] + (i / n + 0.5) * at[2]] }
}

/* ---- Drawing ---- */

// The map's hall: tall windows of colored glass, curtains, and the choir on its steps
fn draw_hall(hall) {
    let page = this.trek.page; let wall = mix(hall.glass[0], "#140a30", 0.62); let name = "choir hall";
    camera(0, 6.2, 21, 0, 4.4, 0, 40);
    sky(mix(wall, "#000000", 0.3), wall); sunlight(-0.35, 0.8, 0.7, 0.95);
    if model(name, page) {
        solid_block(#{ x: 0, y: 8, z: -4.4, w: 60, h: 30, d: 0.6, color: wall });
        solid_block(#{ x: 0, y: -0.5, z: 4, w: 60, h: 1, d: 20, color: mix(hall.glass[0], "#140a30", 0.35) });
        for i in -5..6 {
            let c = hall.glass[(i + 10) % 5]; let x = i * 3.1;
            solid_block(#{ x: x, y: 7.4, z: -4.0, w: 2.1, h: 7.0, d: 0.3, round: 0.12, color: mix(hall.line, wall, 0.45) }); solid_can(#{ x: x, y: 10.9, z: -4.0, w: 2.1, h: 0.3, tilt: 90, color: mix(hall.line, wall, 0.45) });
            solid_block(#{ x: x, y: 7.4, z: -3.84, w: 1.7, h: 6.8, d: 0.12, color: mix(c, "#ffffff", 0.12), look: "glow" }); solid_can(#{ x: x, y: 10.8, z: -3.84, w: 1.7, h: 0.12, tilt: 90, color: mix(c, "#ffffff", 0.12), look: "glow" });
            for k in 0..3 { solid_block(#{ x: x, y: 5.2 + k * 2.1, z: -3.74, w: 1.72, h: 0.12, d: 0.08, color: mix(hall.line, wall, 0.45) }); }
            solid_block(#{ x: x, y: 7.4, z: -3.74, w: 0.1, h: 6.8, d: 0.08, color: mix(hall.line, wall, 0.45) });
        }
        // The steps, each with an edge that shines
        for k in 0..3 { solid_block(#{ x: 0, y: 1.75 - k * 0.7, z: -2.4 + k * 1.7, w: 30, h: 1.5, d: 1.8, round: 0.08, color: mix(hall.glass[1], "#140a30", 0.35 - k * 0.08) }); solid_block(#{ x: 0, y: 2.44 - k * 0.7, z: -1.5 + k * 1.7, w: 30, h: 0.12, d: 0.1, color: hall.line, look: "glow" }); }
        for s in [-1, 1] { for i in 0..7 { solid_can(#{ x: s * (16.6 + i * 0.7), y: 7, z: 1.0 + (i % 2) * 0.35, w: 1.0, h: 18, color: mix(hall.glass[2], "#140a30", 0.15 + (i % 2) * 0.15) }); } }
        end_model();
    }
    solid_model(name, #{ x: 0, y: 0, z: 0 });
    for i in 0..19 {
        let row = i % 3; let spot = i / 3 - 3; let n = i * 2 % 9 + 1;
        let x = spot * 2.6 + row * 0.85 - 0.4; let y = 2.5 - row * 0.7; let z = -2.2 + row * 1.7;
        solid_goo(#{ name: "singer" + i, x: x, y: y + abs(wave(1.6, i * 0.7)) * 0.1, z: z, size: 1.15, color: "n" + n, mood: if singing(i) { "joy" } else { "happy" } });
        let at = on_screen(x, y + 0.2, z + 0.6); if at != () { text("" + n, at.x, at.y, 0.036, "ink"); }
    }
}
// Whether a singer has its mouth open: they take turns
fn singing(i) { wave(0.8, i * 1.1) > 0.2 }
fn draw() {
    let hall = this.hall_now();
    if this.on_map() {
        this.draw_hall(hall);
        this.draw_trek(); this.draw_talk(); return;
    }
    this.draw_board(hall);
    if this.won == 0 { for d in 1..=this.size { this.draw_digit(d); } }
    this.draw_logic_top("host");
    this.draw_logic_bottom();
    if this.trek.screen == "play" && this.won == 0 && !this.talking() { for s in this.spots() { if s.id == "notes" { this.draw_notes(s); } } }
}
// A pencil, which stands on a light button while Notes are on
fn draw_notes(s) {
    let ink = if this.noting { paint("ink") } else { paint("light") };
    if this.dial == this.size { frame(s.x - 0.006, s.y - 0.006, s.w + 0.012, s.h + 0.012, 0.055, 0.011, "light"); }
    if this.noting { rect(s.x, s.y, s.w, s.h, 0.05, "star"); text("Notes on", s.x + s.w / 2.0, s.y + 0.111, fits("Notes on", s.w - 0.02, 0.04), ink); }
    picture("pencil", s.x + s.w / 2.0 - 0.028, s.y + 0.022, 0.056, 0.056, ink);
}
// Which of five colors each cage has, so that none touches another of its own
fn hues() {
    let n = this.size; let hue = this.cages.map(|c| -1);
    for k in 0..hue.len() {
        let taken = [];
        for i in this.cages[k] { let r = i / n; let c = i % n; for j in [if c > 0 { i - 1 } else { i }, if c + 1 < n { i + 1 } else { i }, if r > 0 { i - n } else { i }, if r + 1 < n { i + n } else { i }] { taken.push(hue[this.cage[j]]); } }
        let h = 0; while h < 4 && taken.contains(h) { h += 1; }
        hue[k] = h;
    }
    hue
}
fn draw_board(hall) {
    let at = this.place(); let s = at[2]; let n = this.size; let x0 = at[0]; let y0 = at[1]; let won = this.won > 0; let tip = this.tip; let gap = s * 0.045; let hue = this.hue;
    rect(x0 - 0.014, y0 - 0.014, 0.968, 0.968, 0.04, hall.board);
    let me = this.row * n + this.col; let my_box = this.row / this.high * this.high + this.col / this.wide; let chosen = this.digits[this.row][this.col]; let twice = this.twice; let states = this.states; let joins = this.joins; let cage = this.cage; let digits = this.digits; let high = this.high; let wide = this.wide; let deep = s * 0.05;
    // Each cage is one piece of glass: its squares, and what joins them
    let size = s - gap * 2.0; let round = s * 0.16;
    for i in 0..n * n {
        let x = x0 + (i % n) * s; let y = y0 + (i / n) * s; let fill = hall.glass[hue[cage[i]]]; let joined = joins[i];
        plain_rect(x + gap, y + gap, size, size, round, fill);
        if joined == 0 { continue; }
        if joined % 2 == 1 { plain_rect(x + s * 0.7, y + gap, s * 0.6, size, fill); }
        if joined % 4 > 1 { plain_rect(x + gap, y + s * 0.7, size, s * 0.6, fill); }
        if joined > 3 { plain_rect(x + s * 0.8, y + s * 0.8, s * 0.4, s * 0.4, fill); }
    }
    for i in 0..n * n {
        let r = i / n; let c = i % n; let x = x0 + c * s; let y = y0 + r * s; let joined = joins[i];
        // Light along the top of the glass, and shade along its foot
        let left = if c > 0 && joins[i - 1] % 2 == 1 { 0.0 } else { round * 0.8 + gap }; let far = if joined % 2 == 1 { 0.0 } else { round * 0.8 + gap };
        if r == 0 || joins[i - n] % 4 < 2 { plain_rect(x + left, y + gap + deep * 0.5, s - left - far, deep * 0.6, "#ffffff70"); }
        if joined % 4 < 2 { plain_rect(x + left, y + s - gap - deep * 0.9, s - left - far, deep * 0.9, "#00000038"); }
        if joined % 2 == 1 { plain_rect(x + s - 0.001, y + s * 0.16, 0.002, s * 0.68, "#ffffff48"); }
        if joined % 4 > 1 { plain_rect(x + s * 0.16, y + s - 0.001, s * 0.68, 0.002, "#ffffff48"); }
        if won { continue; }
        if i != me && chosen != 0 && digits[r][c] == chosen { plain_rect(x + gap, y + gap, size, size, round, "#ffffff5c"); }
        else if r == this.row || c == this.col || r / high * high + c / wide == my_box { plain_rect(x + gap, y + gap, size, size, round, "#ffffff24"); }
    }
    // Between the boxes
    for i in 1..n { if i % this.wide == 0 { plain_rect(x0 + i * s - 0.003, y0, 0.006, 0.94, 0.003, hall.line); } if i % this.high == 0 { plain_rect(x0, y0 + i * s - 0.003, 0.94, 0.006, 0.003, hall.line); } }
    let spot = -1;
    if tip != () {
        spot = tip.set[0][0];
        if tip.region >= 0 { let cells = this.regions[tip.region]; let a = cells[0]; let b = cells[n - 1]; frame(x0 + (a % n) * s - 0.004, y0 + (a / n) * s - 0.004, (b % n - a % n + 1) * s + 0.008, (b / n - a / n + 1) * s + 0.008, 0.02, 0.009 + wave(2.0, 0) * 0.002, "star"); }
        for i in tip.look { if i != spot { let g = s * 0.86; ring(x0 + (i % n) * s + (s - g) / 2.0, y0 + (i / n) * s + (s - g) / 2.0, g, g, 0.007, "star"); } }
        rect(x0 + (spot % n) * s + gap, y0 + (spot / n) * s + gap, s - gap * 2.0, s - gap * 2.0, s * 0.16, if tip.why == "mistake" { "bad" } else { "star" });
    }
    for i in 0..n * n {
        let r = i / n; let c = i % n; let x = x0 + c * s; let y = y0 + r * s; let k = cage[i]; let d = digits[r][c]; let here = i == me && !won; let bad = twice[i] || states[k] == "wrong" && d != 0;
        if here { frame(x + 0.002, y + 0.002, s - 0.004, s - 0.004, s * 0.18, if this.dial < 0 { 0.01 } else { 0.005 }, "light"); }
        if d != 0 {
            // The numbers of a cage that adds up wake as goos, and so does the one you're at
            let goos = won || here || bad || states[k] == "right";
            let hop = if won { max(wave(3.4, (r + c) * -0.5), 0.0) * s * 0.08 } else { 0.0 };
            if goos { let g = s * 0.86 * grow("goo" + this.setup + "-" + i + "-" + d); goo(#{ name: "s" + this.setup + "-" + i, x: x + (s - g) / 2.0, y: y + s * 0.95 - g - hop, size: g, color: "n" + d, mood: if won { "joy" } else if bad { "worried" } else { "happy" }, face: 0.52, clear: 0.12 }); }
            text("" + d, x + s / 2.0, y + s * (if goos { 0.68 } else { 0.58 }) - hop, s * (if goos { 0.46 } else { 0.56 }), if goos || i == spot { "ink" } else { "light" });
            if bad && !won { let m = s * 0.3; plain_oval(x + s * 0.66, y + s * 0.04, m, m, "bad"); plain_sign("cross", x + s * 0.66 + m * 0.18, y + s * 0.04 + m * 0.18, m * 0.64, m * 0.64, "light"); }
        } else {
            for note in this.notes[r][c] { let j = note - 1; text("" + note, x + s * (0.2 + (j % 3) * 0.3), y + s * (if n == 9 { 0.42 + (j / 3) * 0.225 } else { 0.5 + (j / 3) * 0.28 }), s * (if n == 9 { 0.25 } else { 0.22 }), if i == spot { "ink" } else { "light" }); }
        }
    }
    // Each cage's sum, in its first square
    for k in 0..this.cages.len() {
        let i = this.cages[k][0]; let words = "" + this.sums[k]; let size = if n == 9 { 0.033 } else { 0.042 }; let w = size * (if words.len() > 1 { 1.3 } else { 0.85 }); let x = x0 + (i % n) * s + 0.004; let y = y0 + (i / n) * s + 0.004;
        plain_rect(x, y, w, size * 1.02, size * 0.35, if states[k] == "right" { "good" } else if states[k] == "wrong" { "bad" } else { "tag" });
        text(words, x + w / 2.0, y + size * 0.54, size * 0.92, if states[k] == "open" { "ink" } else { "light" });
    }
}
// A number to choose, asleep when all of it are there
fn draw_digit(d) {
    let n = this.size; let w = 0.94 / n; let g = min(w * 0.94, 0.13); let x = 0.03 + (d - 0.5) * w; let left = this.left_of(d); let on = left > 0;
    if this.dial == d - 1 { rect(x - g * 0.55, 1.258, g * 1.1, g * 1.12, g * 0.3, fade("light", 0.5)); }
    goo(#{ name: "dial" + d, x: x - g / 2.0, y: 1.265, size: g, color: if on { "n" + d } else { "#8a86b0" }, mood: if on { "happy" } else { "asleep" }, face: 0.52, clear: 0.15 });
    text("" + d, x, 1.265 + g * 0.68, g * 0.52, if on { "ink" } else { fade("ink", 0.6) });
    text(if on { "" + left } else { "" }, x, 1.265 + g + 0.018, 0.034, "light");
}
/* ---- Levels, the clock, hints, and the end are the shared logic boards' (logic_ and draw_logic_) ---- */

fn make(plan) { logic_board(plan) }
fn begin(n) { this.logic_begin(n) }
fn on_frame(seconds) { this.logic_frame(seconds) }
fn spots() { this.logic_spots([["notes", 1, "Notes", if this.noting { "Notes are on" } else { "Notes are off" }]]) }
fn on_spot(id) { this.logic_spot(id) }
fn on_key(key) { this.logic_key(key) }
fn finished() { false }

// On a phone held sideways: the digits go in two rows
fn sideways() {
    let half = 0.03 + 0.94 / this.size * ((this.size + 1) / 2);
    this.logic_sideways([0.01, 0.285, 0.98, 0.975], [[0.02, 1.26, half - 0.02, 0.175], [half, 1.26, 0.98 - half, 0.175]])
}
