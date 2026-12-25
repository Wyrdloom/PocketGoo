/* ---- A stick wherever the finger comes down, or the arrow keys ---- */

fn stick_down(x, y) { this.stick = [x, y]; this.pull = [0.0, 0.0]; this.thumb = true; }
fn stick_move(x, y) {
    if this.stick == () { return; }
    let dx = x - this.stick[0];
    let dy = y - this.stick[1];
    let far = distance(0, 0, dx, dy);
    // (It follows a finger that goes further than it reaches)
    if far > 0.13 { this.stick = [x - dx / far * 0.13, y - dy / far * 0.13]; dx = dx / far * 0.13; dy = dy / far * 0.13; }
    this.pull = if far < 0.012 { [0.0, 0.0] } else { [dx / 0.1, dy / 0.1] };
}
fn stick_up() { this.stick = (); this.pull = [0.0, 0.0]; this.thumb = false; }

// Which way to go, as [right, down], never longer than 1
fn steer() {
    // (A game saved with a thumb on the stick opens without one)
    if this.thumb == true && fingers().len() == 0 { this.stick_up(); }
    let dx = 0.0;
    let dy = 0.0;
    if this.pull != () { dx = this.pull[0]; dy = this.pull[1]; }
    if held("ArrowLeft") || held("a") { dx -= 1.0; }
    if held("ArrowRight") || held("d") { dx += 1.0; }
    if held("ArrowUp") || held("w") { dy -= 1.0; }
    if held("ArrowDown") || held("s") { dy += 1.0; }
    let far = distance(0, 0, dx, dy);
    if far > 1.0 { [dx / far, dy / far] } else { [dx, dy] }
}
fn is_steering(key) { ["ArrowUp", "ArrowDown", "ArrowLeft", "ArrowRight", "w", "a", "s", "d"].contains(key) }
fn draw_stick() {
    if this.stick == () { return; }
    draw_thumb(this.stick[0], this.stick[1], this.pull[0] * 0.07, this.pull[1] * 0.07);
}
// (With a dark edge, so it shows on snow as well)
fn draw_thumb(x, y, right, down) {
    let color = fade(paint("light"), 0.45); let edge = "#1b123648";
    ring(x - 0.128, y - 0.128, 0.256, 0.256, 0.028, edge); ring(x - 0.12, y - 0.12, 0.24, 0.24, 0.012, color);
    plain_oval(x + right - 0.058, y + down - 0.058, 0.116, 0.116, edge); plain_oval(x + right - 0.05, y + down - 0.05, 0.1, 0.1, color);
}
// Where a thumb would go, until it does
fn draw_stick_hint(x, y) { draw_thumb(x, y, 0.0, 0.0); }
// A demo's thumb: it goes toward a way [right, down] as smoothly as a real one, and is drawn like it. A length of 0 rests it
fn demo_steer(dx, dy) {
    let far = max(distance(0, 0, dx, dy), 1.0);
    let was = this.pull ?? [0.0, 0.0];
    this.stick = [0.5, view_height() - 0.3]; this.thumb = false;
    this.pull = [was[0] + (dx / far - was[0]) * 0.25, was[1] + (dy / far - was[1]) * 0.25];
}
