// Five in a Row. Side 1 is you, or blue, and 2 the rival, or red. `line` has the five that won, `hot` the cells of lines that
// are one short of it, and `last` the goo put down last.

fn size() { 11 }

fn start(puzzle) { #{ board: table(size(), size(), 0), turn: 1, wait: 0.0, last: (), line: [], hot: [], count: 0, won: 0, over: false, quip: "", quip_left: 0.0, met: false } }

/* ---- Playing ---- */

fn put(row, col) {
    this.board[row][col] = this.turn;
    this.last = #{ row: row, col: col };
    this.count += 1;
    this.line = winning_line(this.board, 5);
    this.hot = fours(this.board, this.turn, row, col);
    this.over = this.line.len() > 0 || this.count == size() * size();
    if this.over {
        if this.line.len() > 0 { this.won = this.turn; }
        this.hot = [];
        sound(if this.won == 0 { "careful" } else if this.won == 1 || rival() == () { "win" } else { "lose" });
        for at in this.line { let c = cell(at.row, at.col); burst(c.x + c.w / 2.0, c.y + c.h / 2.0, side_look(this.won).color, 8); }
        this.rival_says(if this.won == 2 { "win" } else { "lose" });
        return;
    }
    sound(if this.hot.len() > 0 { "careful" } else if this.turn == 1 { "place" } else { "theirs" });
    if this.turn == 2 && this.hot.len() > 0 { this.rival_says("four"); }
    this.turn = 3 - this.turn;
    this.wait = 0.45;
}

// The cells of a side's lines through a place that need only one more
fn fours(board, side, row, col) {
    let all = [];
    for way in [[0, 1], [1, 0], [1, 1], [1, -1]] {
        for from in -4..=0 {
            let own = [];
            let open = 0;
            for i in 0..5 {
                let r = row + way[0] * (from + i);
                let c = col + way[1] * (from + i);
                if r < 0 || c < 0 || r >= size() || c >= size() { break; }
                if board[r][c] == side { own.push([r, c]); } else if board[r][c] == 0 { open += 1; } else { break; }
            }
            if own.len() == 4 && open == 1 { all += own; }
        }
    }
    all
}

fn on_tap(row, col) {
    if this.over || this.rivals_turn() || this.board[row][col] != 0 { return false; }
    this.put(row, col);
    true
}

fn on_frame(seconds) {
    if demo() { return this.demo_frame(seconds); }
    let more = this.rival_frame(seconds);
    if !this.met { this.met = true; this.rival_says("start"); return true; }
    if this.over || !this.rivals_turn() { return more; }
    this.wait -= seconds;
    let choice = this.think();
    if choice != () && this.wait <= 0.0 {
        let mine = fours(this.board, 1, this.last.row, this.last.col).len() > 0;
        if mine && random(2) == 0 { this.rival_says("block"); }
        this.put(choice[0], choice[1]);
    }
    true
}

/* ---- The demo ---- */
// The game plays itself: each side's place lights up for a moment before its goo goes there, and a new game follows each
// one, with the other side starting it.

// A demo is Blue against the King of Gloom, both as good as the King. (These replace the shared ones.)
fn skill() { if demo() { 3 } else { level().skill } }
fn rival() { if demo() { return content("rivals")[2]; } let n = level().rival; if n == () { () } else { content("rivals")[n] } }
fn rivals_turn() { this.turn == 2 && rival() != () }
fn side_look(side) {
    let foe = rival();
    if side == 1 { #{ who: if foe == () || demo() { "Blue" } else { "You" }, color: if has_color("blue") { "blue" } else { "#2f8bff" }, eyes: "round" } } else { foe ?? #{ who: "Red", color: if has_color("red") { "red" } else { "#e5483f" }, eyes: "slits", hat: "flower", hat_color: "#ffd23f" } }
}

fn demo_new(first) {
    let fresh = start(());
    for key in fresh.keys() { this[key] = fresh[key]; }
    this.turn = first; this.demo_on = true; this.demo_first = first; this.demo_pick = (); this.demo_wait = 1.2; this.met = true;
    this.rival_says("start");
}
fn demo_frame(seconds) {
    if this.demo_on != true { this.demo_new(1); }
    this.rival_frame(seconds);
    if this.demo_pick != () {
        this.demo_wait -= seconds;
        if this.demo_wait <= 0.0 {
            let at = this.demo_pick;
            this.demo_pick = ();
            this.put(at[0], at[1]);
            this.demo_wait = if this.over { 4.0 } else { 0.35 };
        }
        return true;
    }
    this.demo_wait -= seconds;
    if this.over { if this.demo_wait <= 0.0 { this.demo_new(3 - this.demo_first); } return true; }
    // (The first goo goes somewhere near the middle, so no two games are the same)
    let choice = if this.count == 0 { [4 + random(3), 4 + random(3)] } else { this.think() };
    if choice != () && this.demo_wait <= 0.0 { this.demo_pick = choice; this.demo_wait = 1.0; }
    true
}

/* ---- The rival ---- */
// Sprig sees a five coming, and little else. Granny Marl looks at what each place makes and stops, most of the time. The King plays both sides
// some turns ahead, a few positions each frame.

fn think() {
    let skill = skill();
    if skill == 3 {
        let found = this.look_ahead("fives", "steps_from", [this.board, this.turn], #{ ahead: 8, now: 4, most: 420, near: 4 });
        return if found.done { pick(found.steps)[0] } else { () };
    }
    if this.wait > 0.0 { return (); }
    let places = line_places(this.board, 5, 2, if skill == 1 { 9 } else { 4 });
    if places.is_empty() { return [size() / 2, size() / 2]; }
    let best = places[0];
    if best[2] >= 1000 || best[3] >= 1000 { return [best[0], best[1]]; }
    // (Granny Marl's mind wanders now and then)
    let good = if skill == 1 || random(6) == 0 { places } else { let top = max(best[2], best[3]); places.filter(|p| max(p[2], p[3]) >= top - 3) };
    let one = pick(good);
    [one[0], one[1]]
}

// For look_ahead: `at` is the board and whose turn it is. Only the places worth thinking about, and only the forced ones when
// there are any
fn steps_from(at) {
    let side = at[1];
    let places = line_places(at[0], 5, side, 8);
    if places.is_empty() { return if at[0][0][0] == 0 { [[[size() / 2, size() / 2], at, 0]] } else { [] }; }
    let best = places[0];
    if best[2] >= 1000 { return [[[best[0], best[1]], at, 1000000, "over"]]; }
    if best[3] >= 1000 { places = places.filter(|p| p[3] >= 1000); }
    else if best[2] >= 480 { places = [best]; }
    else if places.some(|p| p[3] >= 480) { places = places.filter(|p| p[3] >= 300 || p[2] >= 100); }
    let all = [];
    for p in places {
        let board = at[0];
        board[p[0]][p[1]] = side;
        all.push([[p[0], p[1]], [board, 3 - side], line_worth(board, 5, side)]);
    }
    all
}

/* ---- Telling ---- */

fn finished() {
    if demo() || !this.over { return false; }
    if this.won == 0 { return "A draw. The board is full."; }
    #{ won: this.won == 1 || rival() == (), text: side_does(this.won, "win!", "wins!") }
}
fn told() {
    if this.over { return if this.won == 0 { "A draw" } else { "Five in a row!" }; }
    if demo() && this.hot.len() == 0 { return side_look(this.turn).who + "'s turn"; }
    if this.rivals_turn() && !demo() { return side_look(2).who + " is thinking…"; }
    let turn = if rival() == () || demo() { side_look(this.turn).who + "'s turn" } else { "Your turn" };
    if this.hot.len() > 0 { turn + ". Stop the four!" } else { turn }
}
fn status() { if this.over { "" } else { this.told() } }
fn describe(row, col) { let side = this.board[row][col]; if side == 0 { "Empty" } else { let who = side_look(side).who; if who == "You" { "Yours" } else { who } } }

/* ---- Drawing ---- */

fn draw() {
    this.draw_rivals(0.02, this.told(), ["", ""]);
    let s = cell(0, 0).w;
    // Woven in stripes both ways, so rows and columns are easy to follow
    let one = cell(0, 0); let end = cell(size() - 1, size() - 1);
    for i in 0..size() { if i % 2 == 1 { let c = cell(i, 0); plain_rect(one.x, c.y, end.x + end.w - one.x, c.h, "weave"); } }
    for i in 0..size() { if i % 2 == 1 { let c = cell(0, i); plain_rect(c.x, one.y, c.w, end.y + end.h - one.y, "weave"); } }
    for at in [[2, 2], [2, 8], [5, 5], [8, 2], [8, 8]] { let c = cell(at[0], at[1]); plain_oval(c.x + s * 0.42, c.y + s * 0.42, s * 0.16, s * 0.16, "dots"); }
    let looks = [side_look(1), side_look(2)];
    // Where a finger is: its row and column light up, past the finger too, and a pale goo waits there
    // (In a demo, the place about to be taken)
    let at = if demo() { if this.demo_pick != () { #{ row: this.demo_pick[0], col: this.demo_pick[1] } } else { () } } else { aimed() };
    if at != () && !this.over && (demo() || !this.rivals_turn()) {
        let a = cell(0, 0); let b = cell(size() - 1, size() - 1); let c = cell(at.row, at.col);
        let free = this.board[at.row][at.col] == 0; let look = looks[this.turn - 1];
        let glow = fade(if free { look.color } else { "shade" }, 0.22);
        plain_rect(a.x, c.y, b.x + s - a.x, s, 0.02, glow); plain_rect(c.x, a.y, s, b.y + s - a.y, 0.02, glow);
        if free { let w = s * 1.12; rect(c.x - s * 0.08, c.y - s * 0.08, s * 1.16, s * 1.16, 0.022, fade("#ffffff", 0.9)); goo(#{ name: "aimed", x: c.x + (s - w) / 2.0, y: c.y + s - w, size: w, color: look.color, eyes: look.eyes, foot: if this.turn == 1 { 0 } else { 1 }, clear: 0.75, mood: "joy" }); }
    }
    if this.last != () && !this.over { let c = cell(this.last.row, this.last.col); rect(c.x + 0.003, c.y + 0.003, s - 0.006, s - 0.006, 0.02, fade("gold", 0.75)); }
    if this.over && this.line.len() > 0 {
        let a = cell(this.line[0].row, this.line[0].col);
        let b = cell(this.line[4].row, this.line[4].col);
        let g = grow("line");
        line(a.x + s / 2.0, a.y + s / 2.0, a.x + s / 2.0 + (b.x - a.x) * g, a.y + s / 2.0 + (b.y - a.y) * g, s * 0.95, fade("gold", 0.85));
    }
    for row in 0..size() {
        for col in 0..size() {
            let side = this.board[row][col];
            if side == 0 { continue; }
            let c = cell(row, col);
            let look = looks[side - 1];
            let g = grow("p" + row + "-" + col);
            let w = s * 0.86 * g;
            let mood = if this.over && this.won > 0 { if side == this.won { "joy" } else { "sad" } } else if this.hot.contains([row, col]) { "joy" } else { "" };
            let x = c.x + (s - w) / 2.0;
            let y = c.y + s * 0.95 - w;
            if side == 2 { y += w * 0.1; w *= 0.92; x += w * 0.04; }
            goo(#{ name: "p" + row + "-" + col, x: x, y: y, size: w, color: look.color, eyes: look.eyes, mood: mood, foot: if side == 1 { 0 } else { 1 }, loose: 0.6, clear: 0.45 });
            if side == 2 { let h = w * 0.42; sign(look.hat, x + (w - h) / 2.0, y - h * 0.42, h, h, look.hat_color); }
        }
    }
}
