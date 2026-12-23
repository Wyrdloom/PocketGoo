A script is a set of functions the game calls when something happens. It's written in [Rhai](https://rhai.rs/book/), a small language much like JavaScript.

### The Three Every Game Needs

- **`start(puzzle)`** gives the game's first state: everything it has to remember, such as the board and the score. In every other function that state is called `this`.
- **`draw()`** draws the whole game from its state. It's called whenever something changes, so never change the state in it.
- **`finished()`** says whether it's over: `true` for a win, words for a loss, or `false` to go on.

### When the Player Does Something

- **`on_tap(row, col)`** is for a press on the grid.
- **`on_button(id)`** is for a button from the Pieces tab.
- **`on_press(x, y)`** is for a press anywhere else.
- **`on_key(key)`** is for the keyboard, and for controllers, whose buttons press keys. Under **Game** you choose which.
- **`on_frame(seconds)`** runs over and over, for games that move by themselves.

What these answer matters. `true` means something changed, and makes a step the player can undo. `"keep"` keeps the change without a step. `false` means nothing happened, and any change is thrown away.

### Places and Sizes

The screen is 1 wide. Its height is set on the Game tab. `0, 0` is the top left, so `0.5` across is the middle at any screen size. `cell(row, col)` gives a grid cell's `x`, `y`, `w`, and `h`.

### Letting Others Do the Work

- **Puzzle makers**, on the Game tab, make puzzles for you, such as Sudoku boards, minefields, and word ladders. `start` is given the puzzle.
- **`goo(...)`** draws a character with a face. Give it a name and it moves by itself, and a mood such as `"joy"` or `"worried"`.
- **`glide`, `grow`, `burst`, `rise`, and `shake`** add movement without any timers.
- **`best_move`** plays the other side in board games.

Everything a script can use is listed under the script box, in groups. Press a line to put it in your script.
