<webui-data data-page-title="How to Solve Nonograms" data-page-subtitle="" data-page-description="Learn to solve nonograms, also called picture logic or griddlers: what the numbers mean, overlaps, crossing out, and edges, with examples."></webui-data>

Nonograms go by many names, including picture logic, griddlers, and hanjie. Ours is called [Picture Grid](/games/picture-grid). Numbers beside a grid tell you which cells to fill, and the filled cells make a picture.

<app-guide large>
<app-guide-step image="/img/games/picture-grid/preview.webp" ratio="0.862">

Picture Grid, partly solved.

</app-guide-step>
</app-guide>

## What the Numbers Mean

Each number is a run of filled cells in that row or column. **3 1** means three filled cells in a row, then at least one empty cell, then one filled cell. The runs are always in the order the numbers are written.

## 1. Fill the Lines That Leave No Choice

Add up a line's numbers, plus one empty cell between each two. If that comes to the length of the line, there's only one way to fill it.

In a row of 6, **3 2** needs 3 + 1 + 2 = 6 cells, so it's three filled, one empty, and two filled.

<app-guide large>
<app-guide-step image="/img/games/picture-grid/fill.webp" ratio="0.862">

Here **6 1** needs 6 + 1 + 1 = 8 cells, which is the whole row.

</app-guide-step>
</app-guide>

## 2. Find the Overlap

A long run covers some cells wherever it goes. Say a row of 8 has a single run of **6**. Pushed all the way left, it fills cells 1 to 6. Pushed all the way right, it fills cells 3 to 8. Cells 3 to 6 are filled both ways, so you can fill those four now.

<app-guide large>
<app-guide-step image="/img/games/picture-grid/overlap.webp" ratio="0.862">

A run of 6 in a row of 8. These four cells are filled wherever it starts.

</app-guide-step>
</app-guide>

Any run longer than half the space it has gives you an overlap.

## 3. Cross Out Empty Cells

When a line's runs are all in place, every other cell in it is empty. Turn on **Cross**, or hold a cell, to mark them. Crosses matter as much as filled cells, because they shrink the space left for the lines going the other way.

<app-guide large>
<app-guide-step image="/img/games/picture-grid/cross.webp" ratio="0.862">

The row of 8 is full. That settles the first and last columns, which only have a **1**, so all their other cells are crossed out.

</app-guide-step>
</app-guide>

## 4. Work From the Edges

If the first cell of a row is filled, its first run starts there, so you know its whole length. Fill it in and cross out the cell after it. The same works from the other end, and beside cells you've crossed out.

## 5. Go Back and Forth

Each cell you settle belongs to a row and a column. After you change a row, look at the columns it touched, and the other way around. Most of a puzzle is solved by going back and forth like this.

## When You're Stuck

- Look at the lines with the largest numbers again. A new cross may have made an overlap.
- Check for gaps too small for any run that's left, and cross them out.
- Don't guess from what the picture looks like. Every Picture Grid can be solved one line at a time.

## Practice

[Picture Grid](/games/picture-grid) has boards of 5 by 5, 8 by 8, and 10 by 10. Start with 5 by 5. A row or column's numbers turn green when its runs match.
