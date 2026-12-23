---
id: "1n6sm29e51"
type: "solution"
name: "Fabric Engine Web: a 2D engine for games made of data"
tags:
  - "status:planned"
  - "problem:games-on-pocket-goo-each-need-their-own-drawing-input-and-rules-code"
  - "engine"
order: "041"
created: "2026-12-23T04:19:25Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

A Rust engine in this repo (`engine/`), drawn with WebGL2. A game is data: pieces, colors, an art style, and a small sandboxed script (Rhai). Our own games are made exactly as users' games will be, and each one proves the next part of the engine. It draws only when something changes, to save battery.

## Testing

Every game on the Game List runs on it, on a mid-range phone, without the page stuttering or the phone getting warm.

## Notes

Decided 2026-12-22: 2D first, and ready-made pieces plus scripts. Technical choices that can still change: Rhai for scripts, and WebGL2 directly rather than wgpu, to keep the download small (about 360 KB compressed).
