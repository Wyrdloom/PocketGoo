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

### Levels Without End

Turn on the level maker under **Levels**, and set there how levels grow and what they mix. For each level it calls your **`make(plan)`** with numbers such as `plan.size`, and you give back the level: `#{ rows: ..., stones: ... }`. Use `random(6)` freely, since a level comes out the same each time anyway. When one comes out badly, give `()` and it tries again with other random numbers.

Then ask for a level with **`make_level(number)`**. Levels you made by hand can come first: put them in a list under **Content** and choose it in the level maker. For a new board in every game instead, use `make_level(1, puzzle.seed)`.

### Places and Sizes

The screen is 1 wide. Its height is set on the Game tab. `0, 0` is the top left, so `0.5` across is the middle at any screen size. `cell(row, col)` gives a grid cell's `x`, `y`, `w`, and `h`.

### Letting Others Do the Work

- **Puzzle makers**, on the Game tab, make puzzles for you, such as Sudoku boards, minefields, and word ladders. `start` is given the puzzle.
- **`goo(...)`** draws a character with a face. Give it a name and it moves by itself, and a mood such as `"joy"` or `"worried"`.
- **`glide`, `grow`, `burst`, `rise`, and `shake`** add movement without any timers.
- **`best_move`** plays the other side in board games.

### Music

Choose a **Song** on the Game tab, and it plays with your game for everybody who turns music on. The same songs are in the jukebox, in the Player Panel, so you can hear them all there first. Songs are made to sit under a game's own sounds.

Some songs follow the game. **`music("intensity", 0.7)`** tells yours how exciting it is right now, from `0` for calm to `1`. In "The Goo Lands", drums and horns come in as it rises, and `music("boss", 1)` brings a heavier beat. Set them back to `0` when it's over. A song that doesn't follow those plays on as it is.

If your game has to be heard, such as a rhythm game, choose **No music at all**.

Everything a script can use is listed under the script box, in groups. Press a line to put it in your script.
