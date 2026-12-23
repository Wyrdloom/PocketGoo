<webui-data data-page-title="How to Solve Sudoku" data-page-subtitle="" data-page-description="Learn to solve Sudoku step by step: the rules, finding singles, using notes, and pairs for harder puzzles, then practice on a free one."></webui-data>

Sudoku needs no math. It's about working out where each digit can go. These steps are in the order most people learn them, and the first two are enough for every Easy and Medium puzzle on Pocket Goo.

## The Rules

A Sudoku board is 9 by 9, split into nine boxes of 3 by 3. Fill it so that every row, every column, and every box has each digit from 1 to 9 exactly once. The digits given at the start can't change, and our puzzles have only one solution.

<app-guide large>
<app-guide-step image="/img/games/sudoku/rules.webp" ratio="0.758">

A row, a column, and a box. Each needs every digit from 1 to 9 once.

</app-guide-step>
</app-guide>

## 1. Find the Only Place for a Digit

Pick a digit that already shows up often, such as 7. Look at a box that doesn't have one yet. Every 7 on the board rules out its whole row and column, so cross those off in your mind. If only one cell of the box is left, the 7 goes there.

Do this for each box, then for the next digit. It's the fastest way to begin any puzzle.

<app-guide large>
<app-guide-step image="/img/games/sudoku/place.webp" ratio="0.758">

The four 6s outlined in orange rule out every other empty cell in the top right box, so its 6 goes in the blue cell.

</app-guide-step>
</app-guide>

## 2. Find the Only Digit for a Cell

Now look at one cell instead. List the digits already in its row, its column, and its box. If eight different digits are there, the ninth is the answer.

This works best where the board is crowded. Rows, columns, and boxes with only one or two gaps are the place to look.

<app-guide large>
<app-guide-step image="/img/games/sudoku/cell.webp" ratio="0.758">

The yellow cell's row has 2, 5, and 8. Its column adds 1, 3, 4, and 9, and its box adds 7. Only 6 is left.

</app-guide-step>
</app-guide>

## 3. Write Notes

When both of those stop working, turn on **Notes** and pencil in the digits each cell could still be. Start with cells that have only two or three. Remember to take notes out as you place digits nearby.

<app-guide large>
<app-guide-step image="/img/games/sudoku/3.webp" ratio="0.758">

With **Notes** on, 2 and 3 go in as small digits.

</app-guide-step>
</app-guide>

## 4. Use Pairs

If two cells in the same row can each only be 2 or 5, then one is 2 and the other is 5, even if you don't know which. No other cell in that row can be either, so take 2 and 5 out of the notes for the rest of it. The same goes for columns and boxes.

<app-guide large>
<app-guide-step image="/img/games/sudoku/pair.webp" ratio="0.758">

The outlined cells can only be 6 or 7, so nothing else in their row can be. The last cell in the row loses its 6, which leaves 4.

</app-guide-step>
</app-guide>

## 5. Look Where a Box Meets a Line

If the only places for a 4 in a box are all in one row, the 4 for that row is inside that box. You can rule 4 out in the rest of the row.

<app-guide large>
<app-guide-step image="/img/games/sudoku/line.webp" ratio="0.758">

Here it is with a 3. In the outlined box, only the top two cells can be 3, so the rest of that row can't.

</app-guide-step>
</app-guide>

## When You're Stuck

- Go back to the first step. One new digit often opens up several.
- Check a different part of the board. It's easy to stare at one box too long.
- Don't guess. A wrong guess may not show until much later. Press **Hint** instead, which fills in the cell you've chosen.

## Practice

- [Pocket Sudoku](/games/pocket-sudoku) is 6 by 6, with boxes of 2 by 3. It's a good place to learn steps 1 and 2.
- [Sudoku](/games/sudoku) is the full size, from Easy to Expert, with a new daily puzzle at each level. Hard and Expert need more than the first two steps.
