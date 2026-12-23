---
id: "4an6jjcrad"
type: "task"
name: "Engine core: data, scripts, undo, and the grid piece"
tags:
  - "status:in-review"
  - "solution:fabric-engine-web-a-2d-engine-for-games-made-of-data"
  - "engine"
order: "061"
created: "2026-12-23T04:19:25Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

Loads a game, runs its script with limits on steps and memory, and gives every game undo, reset, and input.

## Notes

Tested in `engine/tests`. Look over the script functions Loners uses (`webapp/root_files/game-data/loners/script.rhai`): they are what creators will write.
