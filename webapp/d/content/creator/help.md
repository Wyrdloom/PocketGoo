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
