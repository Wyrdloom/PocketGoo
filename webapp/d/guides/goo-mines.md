<webui-data data-page-title="How to Clear a Minefield Without Guessing" data-page-subtitle="" data-page-description="Learn the patterns behind minesweeper-style puzzles: counting, flags, comparing numbers, and 1-2-1, then practice on fields that need no guessing."></webui-data>

In [Goo Mines](/games/goo-mines), as in other minesweeper-style puzzles, you uncover every cell that doesn't hide something nasty. Each number says how many of the 8 cells around it do. Every field we make can be cleared by reasoning alone, so if it looks like a guess, there's something you haven't spotted yet.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/preview.webp" ratio="0.87">

A field in Goo Mines, with its first flags.

</app-guide-step>
</app-guide>

## 1. Count the Covered Cells

If a number has exactly as many covered cells around it as it says, all of them hide goo. A 1 that touches a single covered cell is the easiest to spot. Flag it.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/count.webp" ratio="0.87">

The outlined 1 touches a single covered cell, the one in blue. Goo is hiding there.

</app-guide-step>
</app-guide>

## 2. Use Your Flags

Once a number has all the flags it needs, every other cell around it is safe. In Goo Mines, tap the number to uncover the rest at once.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/3.webp" ratio="0.87">

A number with all its flags. Tap it, and the other cells around it open.

</app-guide-step>
</app-guide>

Steps 1 and 2 clear most of a small field. Go around the edge of what's uncovered, and check each number again after every flag.

## 3. Compare Two Numbers

When no number settles anything by itself, look at two side by side. Say a 1 and a 2 are next to each other, and the 2 touches the same covered cells as the 1 plus one more. The cells they share hold only one goo, so the second must be in the extra cell.

It works for safe cells too. If two 1s are side by side, and the second touches everything the first does plus one more cell, that extra cell is safe.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/compare.webp" ratio="0.87">

The last 1 touches the two covered cells in the corner. The 1 beside it touches those and the blue cell, so the blue cell is safe.

</app-guide-step>
</app-guide>

## 4. Learn Two Patterns

These show up along a straight edge, where the covered cells are all on one side of the numbers:

- **1 2 1:** the goo is beside the two 1s, and the cell beside the 2 is safe.
- **1 2 2 1:** the goo is beside the two 2s, and the cells beside the 1s are safe.

Both come from the comparing in step 3. Take away the flags a number already has first: a 3 beside one flag acts as a 2.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/pattern.webp" ratio="0.87">

1 2 1 along the bottom edge. Goo is beside both 1s, and the cell between them is safe.

</app-guide-step>
</app-guide>

## 5. Count What's Left

Near the end, compare how much goo is left with the cells still covered. If the last few cells are settled by the numbers around them, any cell that nothing touches can be worked out from the total.

## Practice

[Goo Mines](/games/goo-mines) opens the first part of the field for you, so you never lose on the first tap. Small is 9 by 9, Medium is 12 by 12, and Large is 14 by 14. For another puzzle that's all reasoning, try [Loners](/games/loners).
