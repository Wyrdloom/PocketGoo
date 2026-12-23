// Pipe Goo: turn the pipes until goo reaches every one.
// A pipe's openings are added up: up 1, right 2, down 4, left 8. `wet` marks the ones goo reaches.

fn start(puzzle) {
    let game = #{ rows: puzzle.rows, cols: puzzle.cols, pipes: puzzle.pipes, source: puzzle.source, wet: [], turns: 0, turning: (), angle: 0.0 };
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
    this.flow();
    sound(if this.wet[row][col] { "flow" } else { "turn" });
    true
}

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
    for row in this.wet { for wet in row { if !wet { return false; } } }
    true
}

fn status() {
    let dry = 0;
    for row in this.wet { for wet in row { if !wet { dry += 1; } } }
    "Dry pipes: " + dry + ". Turns: " + this.turns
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
            let color = mix("dry", "goo", glide("w" + row + "-" + col, if this.wet[row][col] { 1.0 } else { 0.0 }));
            let ends = 0;
            for side in 0..4 {
                if (pipe & (1 << side)) == 0 { continue; }
                ends += 1;
                let a = side * 1.5708 + swing;
                let far = c.w * 0.5;
                line(x, y, x + sin(a) * far, y - cos(a) * far, c.w * 0.34, "ink");
            }
            for side in 0..4 {
                if (pipe & (1 << side)) == 0 { continue; }
                let a = side * 1.5708 + swing;
                let far = c.w * 0.5;
                line(x, y, x + sin(a) * far, y - cos(a) * far, c.w * 0.22, color);
            }
            let source = row == this.source.row && col == this.source.col;
            if source {
                rect(x - c.w * 0.4, y - c.h * 0.4, c.w * 0.8, c.h * 0.8, c.w * 0.2, "ink");
                goo(#{ name: "tank", x: x - c.w * 0.34, y: y - c.h * 0.34, size: c.w * 0.68, color: "goo", foot: 0 });
            } else if ends == 1 {
                // At each end a dry goo sleeps until the goo gets to it.
                plain_oval(x - c.w * 0.34, y - c.h * 0.34, c.w * 0.68, c.h * 0.68, "ink");
                goo(#{ name: "end" + row + "-" + col, x: x - c.w * 0.3, y: y - c.h * 0.3, size: c.w * 0.6, color: color, mood: if this.wet[row][col] { "joy" } else { "sleepy" }, foot: 0 });
            }
        }
    }
}
