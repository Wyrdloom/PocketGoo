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
