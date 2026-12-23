<webui-data data-page-title="Fabric Creator Web" data-page-subtitle="" data-page-description="Make your own small games in your browser with Fabric Creator Web: arrange pieces, draw pictures, and write scripts, or change one of our games."></webui-data>

<webui-restrict-to-role role="1">
<template slot="valid">
<app-creator></app-creator>
<webui-page-help heading="Creator Help" storage-key="pocketgoo-creator-help">
<webui-tabs theme="info">
<webui-button slot="tabs">Finding Your Way</webui-button>
<webui-content slot="content" src="/d/content/creator/start.md" nodetach></webui-content>
<webui-button slot="tabs">Your First Game</webui-button>
<webui-content slot="content" src="/d/content/creator/first-game.md" nodetach></webui-content>
<webui-button slot="tabs">Scripts</webui-button>
<webui-content slot="content" src="/d/content/creator/script.md" nodetach></webui-content>
<webui-button slot="tabs">Fixing Problems</webui-button>
<webui-content slot="content" src="/d/content/creator/help.md" nodetach></webui-content>
</webui-tabs>
</webui-page-help>
</template>
<template slot="invalid">
<webui-quote theme="info">Sign in at the top of the page to begin. You can read the [Creator guide](/creator-guide) without signing in.</webui-quote>

<img src="/img/creator/editor.webp" alt="Fabric Creator Web with a game open: its colors on the left, and the game itself on the right." width="1074" height="679" loading="lazy" style="display:block; width:100%; max-width:1074px; height:auto; margin:16px auto; border-radius:14px;">
</template>
</webui-restrict-to-role>

## What Is Fabric Creator Web?

Fabric Creator Web is a game editor that runs in your browser. It's what we make Pocket Goo's games with, and it's here so you can make your own: puzzles, card games, quizzes, board games, arcade games, and small 3D ones. There's nothing to install.

## What You Can Do

- **Change one of our games.** Open any game on the site, then change its colors, words, levels, or rules. You work on a copy, so nothing on the site changes.
- **Start your own.** Begin with a board to tap, something that moves, or a 3D board, and build on it.
- **Work without code.** Arrange pieces by dragging, draw pictures from shapes, and make levels and sounds.
- **Write the rules.** Scripts decide how a game plays. A list beside the script shows everything it can use, and puts it in when you press it.
- **Play as you go.** The game runs beside the editor and is updated a moment after each change.

It works best on a tablet or computer, where the editor and the game fit side by side.

## Where Your Games Are Kept

Games you make are saved in your browser, not in your account. Download a game to keep a copy or move it to another device. Playing works only in the Creator for now: sharing your games with other players is still to come.

New here? The [Creator guide](/creator-guide) walks you through a first game in about ten minutes.
