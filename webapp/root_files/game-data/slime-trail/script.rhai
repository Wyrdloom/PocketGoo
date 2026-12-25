// Slime Trail: one trail from the first stop to the last, through every cell, passing the stops in order.
// `trail` is the cells so far as [row, col], `way` the only trail there is, and `tip` what a hint shows.

fn start(puzzle) {
    #{ rows: puzzle.rows, cols: puzzle.cols, stops: puzzle.stops, walls: puzzle.walls, trail: [puzzle.stops[0]], way: puzzle.solution, tip: (), hints: 0, says: "" }
}

// The number of the stop at a cell, or 0.
fn stop_at(row, col) { this.stops.index_of([row, col]) + 1 }

fn last() { this.trail[this.trail.len() - 1] }

fn blocked(a, b) { this.walls.contains(a + b) || this.walls.contains(b + a) }

fn reached() {
    let count = 0;
    for at in this.trail { if this.stop_at(at[0], at[1]) > 0 { count += 1; } }
    count
}

// Takes the trail to a cell, or back to one it's been through.
fn go_to(row, col) {
    if row < 0 || col < 0 || row >= this.rows || col >= this.cols { return false; }
    let at = this.trail.index_of([row, col]);
    if at >= 0 {
        if at == this.trail.len() - 1 { return false; }
        this.trail.truncate(at + 1);
        this.tip = (); this.says = "";
        sound("back");
        return true;
    }
    let from = this.last();
    if abs(from[0] - row) + abs(from[1] - col) != 1 || this.blocked(from, [row, col]) { return false; }
    let stop = this.stop_at(row, col);
    if stop > 0 && stop != this.reached() + 1 { return this.not_yet("Stop " + (this.reached() + 1) + " comes before " + stop + "."); }
    // The last stop comes last of all.
    if stop == this.stops.len() && this.trail.len() + 1 < this.rows * this.cols { return this.not_yet("Not yet! " + counted(this.rows * this.cols - this.trail.len() - 1, "other cell") + " first."); }
    this.trail.push([row, col]);
    this.tip = (); this.says = "";
    if stop > 0 { let c = cell(row, col); burst(c.x + c.w / 2, c.y + c.h / 2, "slime2", 14); }
    sound(if stop > 0 { "stop" } else { "step" });
    true
}

// Says why the trail can't go there, once
fn not_yet(words) { if this.says == words { return false; } this.says = words; sound("no"); "keep" }

fn on_tap(row, col) { this.go_to(row, col) }

fn on_drag(row, col, first) { this.go_to(row, col) }

fn on_key(key) {
    let way = switch key { "ArrowUp" => [-1, 0], "ArrowDown" => [1, 0], "ArrowLeft" => [0, -1], "ArrowRight" => [0, 1], _ => () };
    if way == () { return false; }
    let from = this.last();
    if this.go_to(from[0] + way[0], from[1] + way[1]) == true { true } else { "keep" }
}

// How much of the trail is right
fn right_so_far() { let n = 0; while n < this.trail.len() && this.trail[n] == this.way[n] { n += 1; } n }

// A hint first says how far the trail is right, or a cell it comes through soon. The next one mends it, or shows the way there
fn on_button(id) {
    // (A puzzle begun before there were hints has to look its answer up)
    if this.way == () { this.way = puzzle().solution; }
    let good = this.right_so_far(); let long = this.trail.len();
    if this.tip != () && !this.tip.more {
        if good < long { this.trail.truncate(good); this.tip = (); sound("back"); return true; }
        this.tip.more = true; this.tip.says = "Follow the drops."; sound("idea");
        return "keep";
    }
    if this.tip != () { return false; }
    this.hints = (this.hints ?? 0) + 1;
    sound("idea");
    this.tip = if good < long { #{ cells: [this.way[good - 1]], more: false, says: "It's right up to the ringed cell. Press Hint again to go back there." } } else {
        let to = min(good + 3, this.way.len() - 1);
        #{ cells: [this.way[to]], more: false, says: "All right so far! It comes through the ringed cell " + (to - good + 1) + (if to == good { " step" } else { " steps" }) + " from here." }
    };
    "keep"
}
// What a demo does: from stop to stop, without lifting the finger
fn next_press() {
    let act = ["drag"];
    for i in this.trail.len() - 1..this.way.len() { let at = this.way[i]; act += at; if act.len() > 3 && this.stop_at(at[0], at[1]) > 0 { break; } }
    #{ act: act, aim: 0.7, rest: 0.4 }
}
fn words() { if this.tip != () { return this.tip.says; } if (this.says ?? "") != "" { return this.says; } let left = this.rows * this.cols - this.trail.len(); if left == 0 { "There's slime everywhere!" } else { "" + left + (if left == 1 { " cell" } else { " cells" }) + " to go. Next stop: " + (this.reached() + 1) } }

fn finished() { if this.trail.len() < this.rows * this.cols { false } else { #{ won: true, text: "Solved! There's slime everywhere." + with_hints(this.hints) } } }

fn status() { "Cells: " + this.trail.len() + " of " + this.rows * this.cols }

fn describe(row, col) {
    let stop = this.stop_at(row, col);
    (if stop > 0 { "Stop " + stop + ". " } else { "" }) + (if this.trail.contains([row, col]) { "On the trail" } else { "Not covered" })
}

fn draw() {
    let size = cell(0, 0).w;
    for i in 0..this.trail.len() {
        let at = this.trail[i];
        let c = cell(at[0], at[1]);
        plain_rect(c.x, c.y, c.w, c.h, "covered");
    }
    grid_lines();
    let along = [];
    for at in this.trail { let c = cell(at[0], at[1]); along.push([c.x + size / 2, c.y + size / 2]); }
    if along.len() > 1 { let c = cell(this.last()[0], this.last()[1]); along.pop(); along.push([glide("x", c.x) + size / 2, glide("y", c.y) + size / 2]); }
    tube(along, size * 0.56, "slime", "slime2");
    for wall in this.walls {
        let b = cell(wall[2], wall[3]);
        if wall[0] == wall[2] { tube([[b.x, b.y], [b.x, b.y + b.h]], 0.03, "wall"); } else { tube([[b.x, b.y], [b.x + b.w, b.y]], 0.03, "wall"); }
    }
    let head = this.last();
    let h = cell(head[0], head[1]);
    if this.stop_at(head[0], head[1]) == 0 { goo(#{ name: "snail", x: glide("x", h.x) + size * 0.1, y: glide("y", h.y) + size * 0.1, size: size * 0.8, color: "slime2" }); }
    for i in 0..this.stops.len() {
        let c = cell(this.stops[i][0], this.stops[i][1]);
        goo(#{ name: "stop" + i, x: c.x + size * 0.15, y: c.y + size * 0.15, size: size * 0.7, color: "ink", mood: "none", foot: 0 });
        text(i + 1, c.x + size / 2, c.y + size * 0.52, size * 0.38, "#ffffff");
    }
    if this.tip != () {
        ring_cells(this.tip.cells, "hint");
        // The way to it, in drops
        if this.tip.more { let at = this.trail.len(); while at < this.way.len() { let c = cell(this.way[at][0], this.way[at][1]); plain_oval(c.x + c.w * 0.38, c.y + c.h * 0.38, c.w * 0.24, c.h * 0.24, "hint"); if this.way[at] == this.tip.cells[0] { break; } at += 1; } }
    }
    draw_nudge(this.words());
}
