<webui-data data-page-title="Creator Guide" data-page-subtitle="" data-page-description="How to make a game in your browser with Fabric Creator Web: finding your way around, a first game step by step, scripts, and fixing problems."></webui-data>

This guide is for [Fabric Creator Web](/create), the game editor on Pocket Goo. The same help opens from the **Help** bubble while you work there.

## Finding Your Way

Everything in Fabric Creator Web happens in your browser. The first screen lists **Your Games**, three simple games to **Start Fresh** with, and all of ours under **Open One of Ours**. Opening one of ours makes a copy for you, so you can't break the one on the site.

Once a game is open, you change it on the left and play it on the right. On a narrow screen, **Edit** and **Play** switch between the two. The game is updated a moment after each change.

### The Tabs

- **Game:** its name, what it is, how to play, the shape of the screen, and which puzzle maker it uses.
- **Pieces:** what's on the screen: a grid, buttons, words, and pictures. Drag one to move it, or drag its corner to resize it. A grid with see-through colors is made of glass: add two letters or digits to a color to say how solid it is, such as `#6a48b8a6` for its frame.
- **Colors:** the game's colors, each with a name. Change one here and everything that uses it changes.
- **Pictures:** drawings made of simple shapes, which stay sharp at any size.
- **Levels:** the choices a player gets, such as Easy and Hard, or Small and Large. The level maker is here too: set how levels grow and what they mix, see what's coming, and play any of them.
- **Settings:** numbers, words, and switches the script reads, such as a speed or how many lives there are.
- **Content:** lists the game draws from, such as words, questions, or pixel drawings.
- **Sounds:** short tones the game can play.
- **Script:** the rules, in code.

You can get a long way without touching the script. Try opening one of our games and changing its colors, words, levels, and settings first.

### Keeping Your Games

Your games are saved in this browser as you work, and only there. They aren't in your account yet, so they won't show up on another device, and clearing your browser's data for this site deletes them. Press **Download** to keep a copy, and **Open a file** on the first screen to bring it back or move it to another device.

**Undo** goes back up to 100 changes, until you leave the game.

## Your First Game

This takes about ten minutes. You'll turn a plain board into a small puzzle with goo that pops up when you light a cell.

1. On the first screen, choose **A board to tap**, then press **Start** beside it and play a little. Pressing a cell changes it and the cells beside it.
2. On the **Game** tab, give it a name and say what it is.
3. On the **Colors** tab, change **on** to a color you like.
4. On the **Levels** tab, add a number named **most** to both levels: type the name, choose **Number**, and press **Add**. Set it to **9** for Small and **25** for Large. This will be how many presses the player gets.
5. On the **Script** tab, find `fn draw()` near the bottom. Replace that whole function, from `fn draw()` to its last `}`, with this:

```rhai
fn draw() {
    for row in 0..this.size {
        for col in 0..this.size {
            let c = cell(row, col);
            rect(c.x, c.y, c.w, c.h, "off");
            if this.cells[row][col] {
                let name = "goo" + row + "-" + col;
                let size = c.w * 0.8 * grow(name);
                goo(#{ name: name, x: c.x + (c.w - size) / 2, y: c.y + (c.h - size) / 2, size: size, color: "on" });
            }
        }
    }
    grid_lines();
}
```

Each lit cell now has a goo in it. `grow` makes it pop in, and because each goo has a name, it blinks and wobbles without any more help.

6. Now make it possible to lose. Replace `fn finished()` with this:

```rhai
fn finished() {
    let dark = 0;
    for row in this.cells {
        for on in row {
            if !on { dark += 1; }
        }
    }
    if dark == 0 { return true; }
    if this.presses >= level().most { return "Out of presses. Try again!"; }
    false
}
```

Answering `true` means the player won, words mean they lost, and `false` means the game goes on.

7. Last, show how many presses are left. Replace `fn status()` with this:

```rhai
fn status() { "Presses left: " + (level().most - this.presses) }
```

8. Press **Start** and play it. Then press **Download** to keep a copy.

### Where to Go Next

- Change which cells flip, in `fn on_tap`.
- Add a level with 4 rows and columns. Pick its own **most** by playing it.
- Open **Something that moves** to see a game that runs by itself, or **A 3D board** for one with depth.
- Open one of ours that's close to what you want to make, and read its script.

## How a Script Works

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

## Fixing Problems

### A Red Message Shows at the Top

The script has a mistake. The message says what's wrong, and the line's number is marked. The usual causes are a missing `;` at the end of a line, a `{` without its `}`, or a name spelled two ways. If you can't find it, press **Undo** until the message goes.

### Nothing Happens When I Press

- Check that the function answers `true`. With `false`, or nothing, the change is thrown away.
- `on_tap` needs a grid on the Pieces tab. `on_press` only gets presses that hit nothing else.
- A button's **Id** on the Pieces tab has to match the one the script looks for.

### My Changes to a List Don't Stick

`for item in this.items` gives you copies. To change the real ones, go by number: `for i in 0..this.items.len() { this.items[i].x += 1; }`.

### A Function Can't Find a Value

Functions only see their own values and `this`. Keep what you need in the state, or put it on the Settings tab and read it with `setting("name")`.

### Something Isn't Drawn

- Later things cover earlier ones, so draw the background first.
- Check that its color is on the Colors tab, spelled the same.
- Places go from 0 to 1 across. At `x: 50` it's far off the screen.

### My Game Is Gone

Games are kept in the browser you made them in. Look there first, then for a file you downloaded, and open it with **Open a file**.

### Still Stuck?

Use the feedback button at the top of the page to ask us, or suggest what the Creator should do next on the [Feature Requests](/feature-requests) page.
