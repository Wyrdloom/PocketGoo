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
    let color = fade(paint("light"), 0.45);
    ring(this.stick[0] - 0.12, this.stick[1] - 0.12, 0.24, 0.24, 0.012, color);
    plain_oval(this.stick[0] + this.pull[0] * 0.07 - 0.05, this.stick[1] + this.pull[1] * 0.07 - 0.05, 0.1, 0.1, color);
}
// Where a thumb would go, until it does
fn draw_stick_hint(x, y) { let color = fade(paint("light"), 0.45); ring(x - 0.12, y - 0.12, 0.24, 0.24, 0.012, color); plain_oval(x - 0.05, y - 0.05, 0.1, 0.1, color); }
