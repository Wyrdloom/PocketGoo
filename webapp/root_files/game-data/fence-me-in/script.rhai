// Fence Me In. A level is how many squares wide it is, a letter for each square, its number or `.`, and then `i` or `o` for
// each, whether it's inside the fence. Sides are numbered in one list: first those that lie across, row by row, and then
// those that go down. `set` is what the player put on each side: 0 nothing, 1 fence, and 2 a cross for "none here".
// `around` has the four sides of each square, `ends` the two posts of each side, and `meet` the sides at each post.

fn theme() { #{ button: "#e0489a", good: "#2f9e55", star: "#ffd23f", path: "#c9b8ff", panel: "#fffffff4", shade: "#170f33d8" } }
fn journey() { #{ pages: content("fields").map(|s| s.name), each: 10, wild: "Far field", more: "To the far fields" } }
fn field_now() { let all = content("fields"); if this.on_map() { all[this.trek.page] } else { let n = this.trek.level; all[if n > trek_last() || n == 0 { this.setup % 4 } else { trek_page(n) }] } }

fn start(puzzle) {
    let game = new_board();
    game.w = 1; game.h = 1; game.nums = [-1]; game.inside = [0]; game.set = [0]; game.right = [0]; game.around = []; game.ends = []; game.meet = []; game.ropes = []; game.press = (); game.tried = [];
    game.begin(1); game.trek.screen = "map"; game.talk = []; game.told = []; game.tell("start");
    game
}

/* ---- The board ---- */

fn set_up(text, way) {
    let w = parse_int(text.sub_string(0, 1)); let n = (text.len() - 1) / 2; let h = n / w;
    let wide = if way >= 4 { h } else { w }; let high = if way >= 4 { w } else { h };
    let nums = []; nums.pad(n, -1); let inside = []; inside.pad(n, 0);
    let i = -1;
    for c in text.to_chars() {
        if i >= 0 {
            let k = i % n; let at = turned(k % w, k / w, w, h, way); let to = at[1] * wide + at[0];
            if i < n { if c != '.' { nums[to] = parse_int("" + c); } } else if c == 'i' { inside[to] = 1; }
        }
        i += 1;
    }
    let lying = wide * (high + 1); let sides = lying + (wide + 1) * high;
    let right = []; right.pad(sides, 0); let set = []; set.pad(sides, 0);
    let around = [];
    for i in 0..n { let down = lying + i / wide * (wide + 1) + i % wide; let four = [i, i + wide, down, down + 1]; around.push(four); if inside[i] == 1 { for s in four { right[s] = 1 - right[s]; } } }
    let meet = []; for p in 0..(wide + 1) * (high + 1) { meet.push([]); }
    let ends = [];
    for s in 0..sides {
        let two = if s < lying { let p = s / wide * (wide + 1) + s % wide; [p, p + 1] } else { [s - lying, s - lying + wide + 1] };
        ends.push(two); for p in two { meet[p].push(s); }
    }
    this.w = wide; this.h = high; this.nums = nums; this.inside = inside; this.right = right; this.set = set; this.around = around; this.ends = ends; this.meet = meet; this.press = (); this.tried = [];
    this.lay_ropes();
}
fn many(sides, what) { let n = 0; for s in sides { if this.set[s] == what { n += 1; } } n }
// One closed loop that suits every number
fn is_done() {
    let all = 0; for s in this.set { if s == 1 { all += 1; } }
    if all == 0 || this.ropes.len() != 1 || this.ropes[0].len() != all + 1 || this.ropes[0][0] != this.ropes[0][all] { return false; }
    for i in 0..this.nums.len() { if this.nums[i] >= 0 && this.many(this.around[i], 1) != this.nums[i] { return false; } }
    true
}
// Follows the fence from post to post: each rope is a list of posts, and one that's shut ends where it began
fn lay_ropes() {
    let set = this.set; let used = []; used.pad(set.len(), false); let ropes = []; let loose = [];
    for p in 0..this.meet.len() { if this.many(this.meet[p], 1) % 2 == 1 { loose.push(p); } }
    for s in 0..set.len() { if set[s] == 1 { loose.push(this.ends[s][0]); } }
    for from in loose {
        let rope = [from]; let at = from;
        loop {
            let next = -1; for s in this.meet[at] { if set[s] == 1 && !used[s] { next = s; break; } }
            if next < 0 { break; }
            used[next] = true; let two = this.ends[next]; at = if two[0] == at { two[1] } else { two[0] }; rope.push(at);
        }
        if rope.len() > 1 { ropes.push(rope); }
    }
    this.ropes = ropes;
}

fn take_back(step) { let i = step.len(); while i > 0 { i -= 1; this.set[step[i][0]] = step[i][1]; } this.lay_ropes(); }
fn put(list) { let step = []; for s in list { step.push([s[0], this.set[s[0]]]); this.set[s[0]] = s[1]; } this.past.push(step); this.lay_ropes(); }
fn put_side(s, to) { this.put([[s, to]]); sound(["back", "fence", "cross"][to]); this.after_step(); true }
fn turn(s) { this.put_side(s, (this.set[s] + 1) % 3) }
fn do_step(tip) { this.put(tip.set); sound(if tip.set[0][1] == 1 { "fence" } else { "cross" }); this.after_step(); }

/* ---- Hints: the easiest step there is, and why ---- */

fn left_at(sides, to) { let all = []; for s in sides { if this.set[s] == 0 { all.push([s, to]); } } all }
fn find_step() {
    let set = this.set; let right = this.right;
    for s in 0..set.len() {
        if set[s] == 1 && right[s] == 0 { return #{ why: "mistake", says: "This piece of fence can't be right, or the rest won't work out. Take it down?", set: [[s, 0]], look: [], posts: [] }; }
        if set[s] == 2 && right[s] == 1 { return #{ why: "mistake", says: "This cross is where the fence has to go after all. Take it away?", set: [[s, 0]], look: [], posts: [] }; }
    }
    // A number has all its fences, or needs every side that's left
    for i in 0..this.nums.len() {
        let n = this.nums[i]; if n < 0 { continue; }
        let left = this.left_at(this.around[i], 2); if left.len() == 0 { continue; }
        let need = n - this.many(this.around[i], 1);
        if need == 0 { return #{ why: "full", says: if n == 0 { "A 0 has no fence around it at all." } else { "This " + n + " has all its fences, so its other sides stay open." }, set: left, look: [i], posts: [] }; }
        if need == left.len() { return #{ why: "room", says: "This " + n + " needs " + need + " more, and that's just how many sides are left.", set: this.left_at(this.around[i], 1), look: [i], posts: [] }; }
    }
    // At a post the fence goes on one way, or there's none
    for p in 0..this.meet.len() {
        let left = this.left_at(this.meet[p], 2); if left.len() == 0 { continue; }
        let n = this.many(this.meet[p], 1);
        if n == 2 { return #{ why: "two", says: "The fence goes through this post already, and it never crosses or splits.", set: left, look: [], posts: [p] }; }
        if n == 0 && left.len() == 1 { return #{ why: "stuck", says: "A fence here would come to this post and have no way on.", set: left, look: [], posts: [p] }; }
        if n == 1 && left.len() == 1 { return #{ why: "on", says: "The fence ends at this post, and has only one way to go on.", set: this.left_at(this.meet[p], 1), look: [], posts: [p] }; }
    }
    // This would shut a small loop
    for rope in this.ropes {
        let a = rope[0]; let b = rope[rope.len() - 1]; if a == b { continue; }
        for s in this.meet[a] {
            if set[s] != 0 || !this.ends[s].contains(b) { continue; }
            this.set[s] = 1; this.lay_ropes(); let all = this.is_done(); this.set[s] = 0; this.lay_ropes();
            if !all { return #{ why: "loop", says: "A fence here would shut a loop, and there's more that has to be part of it.", set: [[s, 2]], look: [], posts: [a, b] }; }
        }
    }
    // Every way around one number, or around two that touch, has something in common
    let w = this.w; let h = this.h;
    for i in 0..this.nums.len() {
        if this.nums[i] < 0 { continue; }
        let sure = this.sure([i]); if sure.len() > 0 { return #{ why: "one", says: "Try every way around this " + this.nums[i] + ". What's marked is the same in all of them.", set: sure, look: [i], posts: [] }; }
    }
    for i in 0..this.nums.len() {
        if this.nums[i] < 0 { continue; }
        for d in [[1, 0], [0, 1], [1, 1], [-1, 1]] {
            let x = i % w + d[0]; let y = i / w + d[1]; if x < 0 || x >= w || y >= h || this.nums[y * w + x] < 0 { continue; }
            let sure = this.sure([i, y * w + x]); if sure.len() > 0 { return #{ why: "pair", says: "Try every way around these two numbers together. What's marked is the same in all of them.", set: sure, look: [i, y * w + x], posts: [] }; }
        }
    }
    ()
}
// Tries every way to finish the sides of some squares, and gives what all the ways that work have in common. `tried` is
// the board with a way on it, the sides that are still free, whether each was ever fence or open, and the squares
fn sure(squares) {
    let free = []; for i in squares { for s in this.around[i] { if this.set[s] == 0 && !free.contains(s) { free.push(s); } } }
    if free.len() == 0 { return []; }
    free.sort();
    let none = []; none.pad(free.len(), false);
    this.tried = [this.set, free, none, none, squares, free.len() * 2];
    this.try_side(0);
    let all = []; let t = this.tried;
    for k in 0..free.len() { if t[2][k] && !t[3][k] { all.push([free[k], 1]); } else if t[3][k] && !t[2][k] { all.push([free[k], 2]); } }
    this.tried = [];
    all
}
fn try_side(k) {
    if k == this.tried[1].len() {
        for i in 0..k { let at = if this.tried[0][this.tried[1][i]] == 1 { 2 } else { 3 }; if !this.tried[at][i] { this.tried[at][i] = true; this.tried[5] -= 1; } }
        return;
    }
    let s = this.tried[1][k];
    for value in 1..=2 { this.tried[0][s] = value; if this.may_be(s) { this.try_side(k + 1); } if this.tried[5] == 0 { return; } }
    this.tried[0][s] = 0;
}
// Whether what's around a side can still work out
fn may_be(s) {
    for p in this.ends[s] {
        let n = 0; let free = 0; for t in this.meet[p] { let v = this.tried[0][t]; if v == 1 { n += 1; } else if v == 0 { free += 1; } }
        if n > 2 || n == 1 && free == 0 { return false; }
    }
    for i in this.tried[4] {
        let n = 0; let free = 0; for t in this.around[i] { let v = this.tried[0][t]; if v == 1 { n += 1; } else if v == 0 { free += 1; } }
        if n > this.nums[i] || n + free < this.nums[i] { return false; }
    }
    true
}

fn words_now() {
    let n = this.trek.level;
    if this.past.len() == 0 && n > 0 && n < 5 { return content("first")[n - 1]; }
    for i in 0..this.nums.len() { if this.nums[i] >= 0 && this.many(this.around[i], 1) > this.nums[i] { return "A number has more fence around it than it wants."; } }
    let left = 0; for i in 0..this.nums.len() { if this.nums[i] >= 0 && this.many(this.around[i], 1) < this.nums[i] { left += 1; } }
    if left > 0 { "" + left + if left == 1 { " number still wants" } else { " numbers still want" } + " more fence." } else { "Every number is happy. Now make it one loop, with no loose ends." }
}
fn host_joy() { "All snug inside. What a fence!" }

/* ---- What the player does ---- */

fn more_spots() { [] }
fn other_spot(id) { false }
// The board's left and top, and how large a square is
fn place() { let s = min(0.88 / this.w, 0.92 / this.h); [0.5 - this.w * s / 2.0, 0.795 - this.h * s / 2.0, s] }
fn side_near(x, y) {
    let at = this.place(); let fx = (x - at[0]) / at[2]; let fy = (y - at[1]) / at[2]; let w = this.w; let h = this.h;
    if fx < -0.4 || fy < -0.4 || fx > w + 0.4 || fy > h + 0.4 { return -1; }
    let best = -1; let near = 9.0; let lying = w * (h + 1);
    let c = limit(fx.floor().to_int(), 0, w - 1); let r = limit(fy.floor().to_int(), 0, h - 1);
    for one in [[r * w + c, abs(fy - r)], [(r + 1) * w + c, abs(fy - r - 1)], [lying + r * (w + 1) + c, abs(fx - c)], [lying + r * (w + 1) + c + 1, abs(fx - c - 1)]] { if one[1] < near { near = one[1]; best = one[0]; } }
    best
}
fn post_near(x, y) {
    let at = this.place(); let fx = (x - at[0]) / at[2]; let fy = (y - at[1]) / at[2];
    let c = limit((fx + 0.5).floor().to_int(), 0, this.w); let r = limit((fy + 0.5).floor().to_int(), 0, this.h);
    if distance(fx, fy, c, r) > 0.45 { -1 } else { r * (this.w + 1) + c }
}
// `press` is where a finger came down, the post it's at, what it draws (-1 until it does), whether it went anywhere,
// and whether it changed anything
fn on_press(x, y) {
    if this.trek.screen != "play" || this.talking() || this.won > 0 { return false; }
    if this.side_near(x, y) < 0 { return false; }
    this.press = [x, y, this.post_near(x, y), -1, false, false]; this.pick = -1;
    true
}
// Drawn from post to post. Beginning along a fence that's there takes it away instead
fn on_move(x, y) {
    if this.press == () || this.won > 0 { return false; }
    if !this.press[4] && distance(x, y, this.press[0], this.press[1]) < this.place()[2] * 0.4 { return true; }
    this.press[4] = true;
    let to = this.post_near(x, y); if to < 0 { return true; }
    if this.press[2] < 0 { this.press[2] = to; return true; }
    let wide = this.w + 1;
    while this.press[2] != to {
        let at = this.press[2]; let dx = to % wide - at % wide; let dy = to / wide - at / wide;
        let next = if abs(dx) >= abs(dy) { at + if dx > 0 { 1 } else { -1 } } else { at + if dy > 0 { wide } else { -wide } };
        let side = -1; for s in this.meet[at] { if this.ends[s].contains(next) { side = s; } }
        let first = this.press[3] < 0;
        if first { this.press[3] = if this.set[side] == 1 { 0 } else { 1 }; }
        this.press[2] = next; let draws = this.press[3];
        if this.set[side] == draws || draws == 0 && this.set[side] == 2 { continue; }
        if !this.press[5] { this.past.push([]); this.press[5] = true; }
        // (All that's drawn without lifting the finger is one step)
        let step = this.past.pop(); step.push([side, this.set[side]]); this.past.push(step);
        this.set[side] = draws; this.lay_ropes(); sound(if draws == 1 { "fence" } else { "back" });
        this.after_step();
        if this.won > 0 { this.press = (); return true; }
    }
    true
}
fn on_release(x, y) {
    if this.press == () { return false; }
    let press = this.press; this.press = ();
    if press[4] { return true; }
    this.turn(this.side_near(press[0], press[1]))
}
fn board_key(key) {
    let way = key_way(key); let act = key == " " || key == "Enter";
    if way < 0 && !act && key != "x" && key != "Backspace" { return false; }
    let w = this.w; let lying = w * (this.h + 1);
    if this.pick < 0 { this.pick = this.h / 2 * w + w / 2; return true; }
    let s = this.pick;
    if way < 0 { return if act { this.turn(s) } else { this.put_side(s, if this.set[s] == 2 { 0 } else { 2 }) }; }
    // Left and right go along the row, and up and down between those that lie and those that stand
    if way == 1 || way == 3 {
        let d = if way == 1 { 1 } else { -1 };
        let row = if s < lying { w } else { w + 1 }; let c = if s < lying { s % w } else { (s - lying) % (w + 1) };
        if c + d >= 0 && c + d < row { this.pick += d; }
    } else if s < lying {
        let r = s / w - if way == 0 { 1 } else { 0 }; if r >= 0 && r < this.h { this.pick = lying + r * (w + 1) + s % w; }
    } else {
        let r = (s - lying) / (w + 1) + if way == 2 { 1 } else { 0 }; this.pick = r * w + min((s - lying) % (w + 1), w - 1);
    }
    sound("tap");
    true
}
fn status() {
    if this.trek.screen != "play" { return ""; }
    let words = this.trek_name(); if this.pick < 0 { return words; }
    let s = this.pick; let lying = this.w * (this.h + 1); let near = [];
    for i in 0..this.nums.len() { if this.nums[i] >= 0 && this.around[i].contains(s) { near.push(this.nums[i]); } }
    words + ". " + (if s < lying { "Row line " + (s / this.w + 1) + ", column " + (s % this.w + 1) } else { "Row " + ((s - lying) / (this.w + 1) + 1) + ", column line " + ((s - lying) % (this.w + 1) + 1) }) + ": " + ["open", "fence", "cross"][this.set[s]] + if near.len() == 0 { "" } else if near.len() == 1 { ", beside a " + near[0] } else { ", between " + near[0] + " and " + near[1] }
}
fn share() { let n = this.trek.reached - 1; if n < 1 { "" } else { "Fence Me In: closed " + n + if n == 1 { " loop" } else { " loops" } + ", " + this.trek_total() + " stars" } }

/* ---- Drawing ---- */

fn draw() {
    let field = this.field_now();
    if this.on_map() {
        for i in 0..7 { let x = 0.06 + luck(i + this.trek.page * 9) * 0.8; let y = 0.3 + i * 0.145; if x > 0.3 && x < 0.6 { x += 0.32; } goo(#{ name: "sheep" + i, x: x, y: y, size: 0.09, color: field.goos[i % field.goos.len()], mood: if i % 3 == 0 { "asleep" } else { "happy" } }); }
        this.draw_trek(); this.draw_talk(); return;
    }
    this.draw_board(field);
    this.draw_top("host");
    this.draw_bottom();
}
fn post_at(p, at) { let wide = this.w + 1; [at[0] + p % wide * at[2], at[1] + p / wide * at[2]] }
fn draw_board(field) {
    let at = this.place(); let s = at[2]; let w = this.w; let h = this.h; let won = this.won > 0; let tip = this.tip;
    let pad = 0.034;
    rect(at[0] - pad, at[1] - pad, w * s + pad * 2.0, h * s + pad * 2.0, 0.05, field.glass);
    for i in 0..w * h {
        let x = at[0] + i % w * s; let y = at[1] + i / w * s; let gap = s * 0.07; let r = this.nums[i];
        let here = tip != () && tip.look.contains(i);
        rect(x + gap, y + gap, s - gap * 2.0, s - gap * 2.0, s * 0.16, if here { fade("star", 0.55 + wave(2.0, 0) * 0.15) } else if won && this.inside[i] == 1 { fade(field.rope, 0.38) } else { "#ffffff1c" });
        if won && this.inside[i] == 1 {
            let g = s * 0.78 * grow("in" + this.setup + "-" + i); let hop = max(wave(3.4, (i % w + i / w) * -0.6), 0.0) * s * 0.08;
            goo(#{ name: "in" + this.setup + "-" + i, x: x + (s - g) / 2.0, y: y + s * 0.89 - g - hop, size: g, color: field.goos[(i * 7 + i / w) % field.goos.len()], mood: "joy" });
            continue;
        }
        if r < 0 { continue; }
        let n = this.many(this.around[i], 1); let right = n == r && !won;
        text("" + r, x + s / 2.0, y + s * 0.53, s * 0.56, if n > r { "#ff9aa6" } else if right { fade("light", 0.5) } else { "light" });
        if n > r || right && r > 0 { let k = s * 0.24 * grow("mark" + this.setup + "-" + i + (n > r)); plain_oval(x + s * 0.76 - k / 2.0, y + s * 0.25 - k / 2.0, k, k, if right { "good" } else { "bad" }); plain_sign(if right { "check" } else { "cross" }, x + s * 0.76 - k * 0.34, y + s * 0.25 - k * 0.34, k * 0.68, k * 0.68, "light"); }
    }
    // Sides with nothing on them are faint, and those with a cross are shut
    let lying = w * (h + 1);
    for k in 0..this.set.len() {
        let v = this.set[k]; if v == 1 { continue; }
        let a = this.post_at(this.ends[k][0], at); let b = this.post_at(this.ends[k][1], at); let mx = (a[0] + b[0]) / 2.0; let my = (a[1] + b[1]) / 2.0;
        if v == 0 { let long = s * 0.5; if k < lying { plain_rect(mx - long / 2.0, my - 0.003, long, 0.006, 0.003, "#ffffff38"); } else { plain_rect(mx - 0.003, my - long / 2.0, 0.006, long, 0.003, "#ffffff38"); } }
        else { let c = s * 0.2 * grow("cross" + this.setup + "-" + k); plain_sign("cross", mx - c / 2.0, my - c / 2.0, c, c, "#ffffffa8"); }
    }
    let dot = min(s * 0.15, 0.021);
    for p in 0..this.meet.len() { let c = this.post_at(p, at); oval(c[0] - dot / 2.0, c[1] - dot / 2.0, dot, dot, field.post); }
    // The fence is a rope of goo, which goes smoothly around its corners
    let thick = min(s * 0.17, 0.026) * if won { 1.12 + wave(2.4, 0) * 0.1 } else { 1.0 };
    for rope in this.ropes {
        let points = []; let shut = rope[0] == rope[rope.len() - 1];
        for i in 0..rope.len() { points.push(this.post_at(rope[i], at)); }
        if shut { points.remove(0); let a = points[points.len() - 1]; let b = points[0]; let mid = [(a[0] + b[0]) / 2.0, (a[1] + b[1]) / 2.0]; points.insert(0, mid); points.push(mid); }
        tube(points, thick, field.rope, field.rope, s * 0.3);
        // (A loose end looks about for where to go on)
        if !shut { for e in [0, points.len() - 1] { let c = points[e]; let g = thick * 2.1; goo(#{ name: "end" + this.setup + "-" + rope[if e == 0 { 0 } else { rope.len() - 1 }], x: c[0] - g / 2.0, y: c[1] - g / 2.0, size: g, color: field.rope, foot: 0, clear: 0.0, mood: "happy" }); } }
    }
    if tip != () {
        for p in tip.posts { let c = this.post_at(p, at); let g = dot * 2.4 + wave(2.0, 0) * 0.006; ring(c[0] - g / 2.0, c[1] - g / 2.0, g, g, 0.007, "star"); }
        for one in tip.set { this.draw_side(one[0], at, "star", one[1]); }
    }
    if this.pick >= 0 { this.draw_side(this.pick, at, "light", 3); }
}
// A side that's pointed at: where a fence goes a bar, for a cross a cross in a ring, and for the keyboard's place a frame
fn draw_side(k, at, color, what) {
    let a = this.post_at(this.ends[k][0], at); let b = this.post_at(this.ends[k][1], at); let s = at[2]; let mx = (a[0] + b[0]) / 2.0; let my = (a[1] + b[1]) / 2.0;
    let flat = k < this.w * (this.h + 1); let long = s * 0.74; let thin = s * 0.26 + wave(2.0, 0) * 0.004;
    if what == 1 { let t = thin * 0.6; if flat { rect(mx - long / 2.0, my - t / 2.0, long, t, t / 2.0, color); } else { rect(mx - t / 2.0, my - long / 2.0, t, long, t / 2.0, color); } }
    else if what == 3 { if flat { frame(mx - long / 2.0, my - thin / 2.0, long, thin, thin / 2.0, 0.008, color); } else { frame(mx - thin / 2.0, my - long / 2.0, thin, long, thin / 2.0, 0.008, color); } }
    else { let g = s * 0.36 + wave(2.0, 0) * 0.005; plain_oval(mx - g / 2.0, my - g / 2.0, g, g, color); plain_sign("cross", mx - g * 0.3, my - g * 0.3, g * 0.6, g * 0.6, "ink"); }
}
/* ---- Levels, the clock, hints, and the end: what every board of this kind has ---- */
// The board itself writes set_up(text, way), which reads a level's letters, turned or seen from the other side by `way`
// (0 to 7), is_done(), find_step(), which gives a hint as #{ why, says, set, look }, do_step(tip), take_back(step), and
// words_now(). `past` is every step so far, `tip` the hint that shows, and `spent` the seconds it has taken.

fn new_board() {
    #{ v: 1, trek: new_trek(), diary: new_diary(), told: [], talk: [], said: 0, quiet: 0.0, setup: 0, past: [], hints: 0, tip: (), says: "", says_time: 0.0, spent: 0.0, times: [], fastest: false, won: 0, end: 0.0, pick: -1 }
}
// A board past the last level: one that was worked out beforehand, and later on seen from its other sides
fn make(plan) { let n = plan.number - trek_last() - 1; if n < 0 { n = plan.number; } board_at(n) }
fn board_at(n) { let all = content("more"); let k = all.len(); #{ text: all[n % k], way: (n / k) % 8 } }
fn begin(n) {
    let one = if n == 0 { board_at(this.trek.day * 83 + 7) } else if n <= trek_last() { #{ text: content("levels")[n - 1], way: 0 } } else { make_level(n) };
    if n == 0 { one.way = (this.trek.day / content("more").len() + 5) % 8; }
    this.setup += 1; this.past = []; this.hints = 0; this.tip = (); this.says = ""; this.says_time = 0.0; this.spent = 0.0; this.won = 0; this.end = 0.0; this.pick = -1;
    this.set_up(one.text, one.way);
    if n > trek_last() { this.tell("wild"); } else if n > 0 { this.tell("level" + n); }
}
// Where a square goes when a board is seen from its other side: [column, row] of one that's w by h
fn turned(x, y, w, h, way) { if way % 2 == 1 { x = w - 1 - x; } if way / 2 % 2 == 1 { y = h - 1 - y; } if way >= 4 { [y, x] } else { [x, y] } }

fn say(words) { this.says = words; this.says_time = 3.2; }
fn stars_now() { if this.hints == 0 { 3 } else if this.hints <= 3 { 2 } else { 1 } }
// After every step. The win is kept here at once, and its card comes a moment later
fn after_step() {
    this.tip = ();
    if this.won > 0 || !this.is_done() { return; }
    this.won = this.stars_now(); this.end = 1.7; this.pick = -1; this.says_time = 0.0;
    let n = this.trek.level; let took = max(this.spent.to_int(), 1);
    this.fastest = false;
    if n > 0 {
        while this.times.len() < n { this.times.push(0); }
        if this.times[n - 1] == 0 || took < this.times[n - 1] { this.fastest = this.times[n - 1] > 0; this.times[n - 1] = took; }
    }
    this.trek_won(this.won);
    sound("all"); fireworks(["star", "hero", "light", "star"], 0.62);
}
fn undo_one() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    this.take_back(this.past.pop()); this.tip = (); this.says_time = 0.0; sound("back");
    true
}
fn all_back() {
    if this.won > 0 || this.past.len() == 0 { return false; }
    while this.past.len() > 0 { this.take_back(this.past.pop()); }
    this.tip = (); this.says_time = 0.0; sound("back");
    true
}
// The first press shows where to look and why, and the second does it
fn hint() {
    if this.won > 0 { return false; }
    if this.tip != () { let tip = this.tip; this.do_step(tip); return true; }
    let tip = this.find_step(); if tip == () { return false; }
    this.tip = tip; this.hints += 1; this.says_time = 0.0; sound("idea");
    true
}

fn on_frame(seconds) {
    if this.talk_frame(seconds) || this.trek.screen != "play" { return true; }
    if this.says_time > 0.0 { this.says_time -= seconds; }
    if this.won == 0 { this.spent += seconds; return true; }
    this.end -= seconds;
    if this.end <= 0.0 { this.trek.screen = "end"; sound("win"); if this.trek.level == trek_last() { this.tell("end"); } }
    true
}

fn spots() {
    if this.talking() { return talk_spots(); }
    if this.on_map() { return this.trek_spots(); }
    if this.trek.screen == "end" { return this.trek_end_spots(); }
    if this.won > 0 { return []; }
    let none = this.past.len() == 0;
    let all = [#{ id: "map", x: 0.03, y: 0.03, w: 0.12, h: 0.12, label: "The map" }];
    for s in riddle_row([["undo", 1, "Undo", "Take back a step", none], ["again", 1, "Again", "Take back every step", none], ["hint", 1.2, if this.tip != () { "Do it" } else { "Hint" }, if this.tip != () { "Do what the hint says" } else { "Show where to look, and why" }]]) { all.push(s); }
    all + this.more_spots()
}
fn on_spot(id) {
    if this.talk_spot(id) { return "keep"; }
    if this.trek.screen != "play" { return this.trek_spot(id); }
    if this.won > 0 { return false; }
    let done = switch id { "map" => { return this.trek_spot(id); } "undo" => this.undo_one(), "again" => this.all_back(), "hint" => this.hint(), _ => this.other_spot(id) };
    if done { "keep" } else { false }
}
fn on_key(key) {
    if this.talk_key(key) { return true; }
    if this.trek.screen != "play" { return this.trek_key(key); }
    if this.talking() { return false; }
    if this.won > 0 { return true; }
    switch key { "z" => this.on_spot("undo"), "r" => this.on_spot("again"), "h" => this.on_spot("hint"), "m" => this.on_spot("map"), _ => this.board_key(key) }
}
fn finished() { false }

// The top: the map, the level, the clock, and the stars it would give. Below it the host, who says what a hint is about
fn draw_top(color) {
    draw_riddle_top(#{ x: 0.03, y: 0.03, w: 0.12, h: 0.12 }, this.trek_name(), minutes(this.spent), this.stars_now());
    let tip = this.tip; let words = if this.won > 0 { host_joy() } else if tip != () { tip.says } else if this.says_time > 0.0 { this.says } else { this.words_now() };
    goo(#{ name: "host", x: 0.03, y: 0.165, size: 0.125, color: color, mood: if this.won > 0 { "joy" } else if tip != () && tip.why == "mistake" { "worried" } else { "happy" }, look_x: 0.5, look_y: if tip != () { 1.0 } else { 0.3 } });
    plain_rect(0.166, 0.205, 0.03, 0.03, 0.005, paint("panel"), 45);
    rect(0.176, 0.163, 0.794, 0.125, 0.035, paint("panel"));
    text_box(words, 0.196, 0.168, 0.754, 0.115, 0.041, paint("ink"));
}
fn draw_bottom() {
    if this.trek.screen == "end" {
        if this.talking() { this.draw_talk(); return; }
        let n = this.trek.level;
        let says = "It took " + minutes(this.spent) + (if this.fastest { ", your fastest yet" } else if n > 0 && n <= this.times.len() && this.times[n - 1] < this.spent.to_int() { ". Your fastest is " + minutes(this.times[n - 1]) } else { "" }) + ".";
        if this.won < 3 { says += if this.won == 2 { " 3 stars take no hints." } else { " 2 stars take 3 hints at most." }; }
        this.draw_trek_end(#{ title: ["Well done!", "Lovely work!", "All by yourself!"][this.won - 1], good: true, stars: this.won, goo: "hero", says: says });
        return;
    }
    if this.won == 0 && !this.talking() { draw_riddle_row(this.spots().filter(|s| ["undo", "again", "hint"].contains(s.id)), #{ hint: paint("good") }, if this.tip != () { "hint" } else { "" }); }
    this.draw_talk();
}
