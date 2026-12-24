<webui-data data-page-title="How to Clear a Minefield Without Guessing" data-page-subtitle="" data-page-description="Learn the patterns behind minesweeper-style puzzles: counting, flags, comparing numbers, and 1-2-1, then practice on fields that need no guessing."></webui-data>

In [Goo Mines](/games/goo-mines), as in other minesweeper-style puzzles, you clear a field without touching the nasty ones. Here a goo sleeps on every square. You wake the friendly ones and leave the grumpy ones asleep. Each number says how many of the 8 goos around it are grumpy. Every field we make can be cleared by reasoning alone, so if it looks like a guess, there's something you haven't spotted yet.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/preview.webp" ratio="0.87">

A field in Goo Mines, with its first flags.

</app-guide-step>
</app-guide>

## 1. Count the Sleeping Goos

If a number has exactly as many sleeping goos around it as it says, all of them are grumpy. A 1 that touches a single goo is the easiest to spot. Flag it.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/count.webp" ratio="0.87">

The outlined 1 touches a single goo, the one in the outlined square. It's a grumpy one.

</app-guide-step>
</app-guide>

## 2. Use Your Flags

Once a number has all the flags it needs, every other goo around it is friendly. In Goo Mines, tap the number to wake the rest at once.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/3.webp" ratio="0.87">

A number with all its flags. Tap it, and the other goos around it wake up.

</app-guide-step>
</app-guide>

Steps 1 and 2 clear most of a small field. Go around the edge of what's clear, and check each number again after every flag.

## 3. Compare Two Numbers

When no number settles anything by itself, look at two side by side. Say a 1 and a 2 are next to each other, and the 2 touches the same goos as the 1 plus one more. Only one of the goos they share is grumpy, so the second grumpy one must be the extra goo.

It works for friendly goos too. If two 1s are side by side, and the second touches everything the first does plus one more goo, that extra goo is friendly.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/compare.webp" ratio="0.87">

The last 1 touches the two goos in the corner. The 1 beside it touches those and the outlined goo, so the outlined goo is friendly.

</app-guide-step>
</app-guide>

## 4. Learn Two Patterns

These show up along a straight edge, where the sleeping goos are all on one side of the numbers:

- **1 2 1:** the grumpy goos are beside the two 1s, and the goo beside the 2 is friendly.
- **1 2 2 1:** the grumpy goos are beside the two 2s, and the goos beside the 1s are friendly.

Both come from the comparing in step 3. Take away the flags a number already has first: a 3 beside one flag acts as a 2.

<app-guide large>
<app-guide-step image="/img/games/goo-mines/pattern.webp" ratio="0.87">

1 2 1 along the bottom edge. The goos beside both 1s are grumpy, and the one between them is friendly.

</app-guide-step>
</app-guide>

## 5. Count What's Left

Near the end, compare how many grumpy goos are left with how many still sleep. If the last few are settled by the numbers around them, any goo that no number touches can be worked out from the total.

## Practice

[Goo Mines](/games/goo-mines) opens the first part of the field for you, so you never lose on the first tap. Small is 9 by 9, Medium is 12 by 12, and Large is 14 by 14. For another puzzle that's all reasoning, try [Loners](/games/loners).
