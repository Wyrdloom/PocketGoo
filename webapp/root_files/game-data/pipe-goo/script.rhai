// Pipe Goo: turn the pipes until goo reaches every one.
// A pipe's openings are added up: up 1, right 2, down 4, left 8. `wet` marks the ones goo reaches.
// `answer` is how they fit, and `tip` the pipe a hint points at.

fn start(puzzle) {
    let game = #{ rows: puzzle.rows, cols: puzzle.cols, pipes: puzzle.pipes, source: puzzle.source, wet: [], turns: 0, turning: (), angle: 0.0, answer: puzzle.solution, tip: (), hints: 0 };
    game.flow();
    game
}

fn flow() {
    let wet = table(this.rows, this.cols, false);
    let next = [[this.source.row, this.source.col]];
    wet[this.source.row][this.source.col] = true;
    let ways = [[-1, 0, 1, 4], [0, 1, 2, 8], [1, 0, 4, 1], [0, -1, 8, 2]];
    while next.len() > 0 {
        let at = next.pop();
        for way in ways {
            let r = at[0] + way[0];
            let c = at[1] + way[1];
            if r < 0 || c < 0 || r >= this.rows || c >= this.cols || wet[r][c] { continue; }
            if (this.pipes[at[0]][at[1]] & way[2]) == 0 || (this.pipes[r][c] & way[3]) == 0 { continue; }
            wet[r][c] = true;
            next.push([r, c]);
        }
    }
    this.wet = wet;
}

fn turn(row, col, back) {
    let pipe = this.pipes[row][col];
    this.pipes[row][col] = if back { ((pipe >> 1) | (pipe << 3)) & 15 } else { ((pipe << 1) | (pipe >> 3)) & 15 };
    this.turning = [row, col];
    this.angle = if back { 1.0 } else { -1.0 };
    this.turns += 1;
    this.tip = ();
    let was = this.wet;
    this.flow();
    // Goo that rushes on through pipes that were ready for it
    let more = 0;
    for r in 0..this.rows { for c in 0..this.cols { if this.wet[r][c] && !was[r][c] { more += 1; let p = this.pipes[r][c]; if p == 1 || p == 2 || p == 4 || p == 8 { let a = cell(r, c); burst(a.x + a.w / 2, a.y + a.h / 2, "goo", 10); } } } }
    if more > 3 { let a = cell(row, col); rise("+" + more, limit(a.x + a.w / 2, 0.1, 0.9), max(a.y, 0.06), 0.06 + min(more, 20) * 0.002, "#ffffff"); }
    sound(if more > 7 { "rush" } else if more > 3 { "stream" } else if this.wet[row][col] { "flow" } else { "turn" });
    true
}

// A hint points at a pipe beside the goo that has to turn, or anywhere when those are right. Pressed again, it turns it
fn on_button(id) {
    // (A puzzle begun before there were hints has to look its answer up)
    if this.answer == () { this.answer = puzzle().solution; }
    if this.tip != () { let at = this.tip; this.turn(at[0], at[1], false); if this.pipes[at[0]][at[1]] != this.answer[at[0]][at[1]] { this.tip = at; } return true; }
    let best = this.next_pipe();
    if best == () { return false; }
    this.tip = best;
    this.hints = (this.hints ?? 0) + 1;
    sound("idea");
    "keep"
}
// A pipe that isn't right yet, beside the goo if there is one there
fn next_pipe() {
    let best = (); let near = 9;
    for r in 0..this.rows { for c in 0..this.cols {
        if this.pipes[r][c] == this.answer[r][c] { continue; }
        let far = if this.wet[r][c] { 1 } else { 3 };
        for way in [[-1, 0], [0, 1], [1, 0], [0, -1]] { let y = r + way[0]; let x = c + way[1]; if y >= 0 && x >= 0 && y < this.rows && x < this.cols && this.wet[y][x] { far = min(far, 2); } }
        if far < near { near = far; best = [r, c]; }
    } }
    best
}
// What a demo does: it follows the goo, and turns each pipe the short way round
fn next_press() {
    let at = this.at_pipe;
    if at == () || this.pipes[at[0]][at[1]] == this.answer[at[0]][at[1]] { at = this.next_pipe(); this.at_pipe = at; }
    if at == () { return (); }
    this.tip = at;
    let pipe = this.pipes[at[0]][at[1]];
    #{ act: [if (((pipe >> 1) | (pipe << 3)) & 15) == this.answer[at[0]][at[1]] { "hold" } else { "cell" }] + at, aim: 0.3, rest: 0.2 }
}
fn dry() { let n = 0; for row in this.wet { for wet in row { if !wet { n += 1; } } } n }
fn words() { let n = this.dry(); if this.tip != () { "The ringed pipe isn't right yet. Hint again turns it for you." } else if n == 0 { "It flows!" } else { "" + n + (if n == 1 { " pipe is" } else { " pipes are" }) + " still dry" } }

fn on_tap(row, col) { this.turn(row, col, false) }

fn on_long(row, col) { this.turn(row, col, true) }

// A pipe swings into place.
fn on_frame(seconds) {
    if this.turning == () { return false; }
    this.angle -= this.angle * min(seconds * 18.0, 1.0);
    if abs(this.angle) < 0.03 { this.turning = (); this.angle = 0.0; }
    true
}

fn finished() {
    if this.dry() > 0 { return false; }
    #{ won: true, text: "It flows! Every pipe is full of goo, after " + this.turns + " turns." + with_hints(this.hints) }
}

fn status() {
    "Dry pipes: " + this.dry() + ". Turns: " + this.turns
}

fn describe(row, col) {
    let pipe = this.pipes[row][col];
    let open = [];
    if (pipe & 1) != 0 { open.push("up"); }
    if (pipe & 2) != 0 { open.push("right"); }
    if (pipe & 4) != 0 { open.push("down"); }
    if (pipe & 8) != 0 { open.push("left"); }
    let says = "";
    for way in open { says += (if says == "" { "" } else { ", " }) + way; }
    "Opens " + says + (if this.wet[row][col] { ". Has goo" } else { ". Dry" })
}

fn draw() {
    for row in 0..this.rows {
        for col in 0..this.cols {
            let c = cell(row, col);
            let pipe = this.pipes[row][col];
            let x = c.x + c.w / 2;
            let y = c.y + c.h / 2;
            let swing = if this.turning == [row, col] { this.angle * 1.5708 } else { 0.0 };
            let wet = glide("w" + row + "-" + col, if this.wet[row][col] { 1.0 } else { 0.0 });
            let color = mix("dry", "goo", wet);
            let ends = [];
            for side in 0..4 { if (pipe & (1 << side)) != 0 { ends.push(side * 1.5708 + swing); } }
            // Which ends a run of pipe goes between: straight through, round a corner, or into the middle.
            let runs = if ends.len() == 2 { [[0, 1]] } else if ends.len() == 4 { [[0, 2], [1, 3]] } else if ends.len() == 1 { [[0]] } else if (pipe & 5) == 5 { [[if (pipe & 2) != 0 { 1 } else { 2 }], [0, if (pipe & 2) != 0 { 2 } else { 1 }]] } else { [[if pipe == 11 { 0 } else { 1 }], [if pipe == 11 { 1 } else { 0 }, 2]] };
            for layer in 0..2 {
                let wide = c.w * (if layer == 0 { 0.4 } else { 0.25 });
                let far = c.w * 0.485 - wide / 2;
                for run in runs {
                    let a = ends[run[0]];
                    let along = [[x + sin(a) * far, y - cos(a) * far], [x, y]];
                    if run.len() > 1 {
                        let b = ends[run[1]];
                        // (A straight one in a single piece, so no line shows at its middle)
                        if abs(abs(a - b) - 3.14159) < 0.01 { along.pop(); }
                        along.push([x + sin(b) * far, y - cos(b) * far]);
                    }
                    let fill = if layer == 0 { "glass" } else { mix("empty", "goo", wet) };
                    tube(along, wide, fill, fill, c.w * 0.26);
                }
            }
            // A collar where it meets the next
            for a in ends { rect(x + sin(a) * c.w * 0.435 - c.w * 0.25, y - cos(a) * c.w * 0.435 - c.w * 0.055, c.w * 0.5, c.w * 0.11, c.w * 0.03, "collar", a * 57.29578); }
            let source = row == this.source.row && col == this.source.col;
            if source {
                rect(x - c.w * 0.42, y - c.h * 0.42, c.w * 0.84, c.h * 0.84, c.w * 0.2, "collar"); dent(x - c.w * 0.35, y - c.h * 0.35, c.w * 0.7, c.h * 0.7, c.w * 0.15, "inside");
                goo(#{ name: "tank", x: x - c.w * 0.34, y: y - c.h * 0.34, size: c.w * 0.68, color: "goo", foot: 0 });
            } else if ends.len() == 1 {
                // At each end a dry goo sleeps until the goo gets to it.
                oval(x - c.w * 0.39, y - c.h * 0.39, c.w * 0.78, c.h * 0.78, "collar"); dent_oval(x - c.w * 0.32, y - c.h * 0.32, c.w * 0.64, c.h * 0.64, 0, "inside");
                goo(#{ name: "end" + row + "-" + col, x: x - c.w * 0.3, y: y - c.h * 0.3, size: c.w * 0.6, color: color, mood: if this.wet[row][col] { "joy" } else { "sleepy" }, foot: 0 });
            }
        }
    }
    if this.tip != () { ring_cells([this.tip], "hint"); }
    draw_nudge(this.words());
}
