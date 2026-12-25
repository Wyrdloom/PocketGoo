// Sudoku on a board of any size: every row, column, and box has each digit once. What the digits do and how they look is
// shared (`digits_...` in the Creator's guide), so a function here of the same name as one of those changes it.

fn start(puzzle) { digits_start(puzzle) }
fn on_tap(row, col) { this.digits_tap(row, col) }
// The keyboard's place is the chosen cell
fn on_focus(row, col) { this.digits_tap(row, col) }
fn on_button(id) { this.digits_button(id) }
fn lit(id) { id == "notes" && this.noting }
fn next_press() { this.digits_demo() }
fn finished() { this.digits == this.solution }
fn status() { this.digits_status() }
fn describe(row, col) { this.digits_describe(row, col) }
fn draw() { this.digits_draw(); }
fn sideways() { this.digits_sideways() }
