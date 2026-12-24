<webui-data data-page-title="Pocket Sudoku" data-page-subtitle="" data-page-description="Play Pocket Sudoku free in your browser. A quick Sudoku on a 6 by 6 board, for when you have a couple of minutes." data-page-image="/img/games/pocket-sudoku/share.jpg" data-page-image-alt="Pocket Sudoku, a game on Pocket Goo"></webui-data>

<app-game src="/game-data/pocket-sudoku"></app-game>

A quick Sudoku on a 6 by 6 board, for when you have a couple of minutes.

*Puzzle game: mini sudoku, numbers, logic, 6 by 6*

<webui-page-help heading="How to Play Pocket Sudoku" storage-key="pocketgoo-game-help" place="title-bar" beside=".help-place">
<webui-tabs theme="info">
<webui-button slot="tabs" start-icon="circle_question">How to Play</webui-button>
<webui-content slot="content" nodetach>

## How to Play

<app-guide>
<app-guide-step number="1" image="/img/games/pocket-sudoku/1.webp" ratio="0.758">

Fill the board so every row, every column, and every 2 by 3 box has each digit from 1 to 6 once.

</app-guide-step>
<app-guide-step number="2" image="/img/games/pocket-sudoku/2.webp" ratio="0.758">

Tap a cell, then tap a digit. Tap the same digit again to take it out.

</app-guide-step>
<app-guide-step number="3" image="/img/games/pocket-sudoku/3.webp" ratio="0.758">

Turn on **Notes** to pencil in the digits a cell might be.

</app-guide-step>
<app-guide-step number="4" image="/img/games/pocket-sudoku/4.webp" ratio="0.758">

**Hint** fills in the chosen cell for you. A digit that breaks a rule turns red.

</app-guide-step>
</app-guide>

Everyone gets the same daily puzzle, and a new one starts at midnight. Press **New Puzzle** for as many extra ones as you like.

</webui-content>
<webui-button slot="tabs" start-icon="gamepad">Controls</webui-button>
<webui-content slot="content" nodetach>

## Controls

On a keyboard: move with the arrow keys and type a digit. Press N for notes, H for a hint, and Backspace to clear a cell.

With a controller, on a phone or a computer: move with the stick or D-pad. RB goes to the digits and back, and A chooses one. Press X for notes, Y for a hint, and B to clear a cell. Start pauses, and LB takes back a step.

</webui-content>
<webui-button slot="tabs" start-icon="lightbulb">Tips</webui-button>
<webui-content slot="content" nodetach>

## Tips

- Look for a row, column, or box with only one or two gaps.
- Take one digit at a time and see where it can still go in each box.
- With six digits instead of nine, notes are rarely needed on the easy level.

</webui-content>
<webui-button slot="tabs" start-icon="book">Solving Sudoku</webui-button>
<webui-content slot="content" src="/d/content/guides/sudoku.md?help" nodetach></webui-content>
</webui-tabs>
</webui-page-help>

Want to change how it looks or plays? [Open Pocket Sudoku in Fabric Creator Web](/create?game=pocket-sudoku) and make it your own.

More to play: [logic puzzles](/logic-puzzles), [number games](/number-games), [puzzle games](/puzzle-games), [daily puzzles](/daily-puzzles), or [every game](/).
