---
id: "nbazv2z1v1"
type: "task"
name: "Load the engine only where a game is"
tags:
  - "status:in-review"
  - "solution:fabric-engine-web-a-2d-engine-for-games-made-of-data"
  - "engine"
order: "0U1"
created: "2026-12-23T04:19:25Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

The site's worker shares one WebAssembly file with the engine, so every page now loads all of it. Split them, or start the worker only when a page asks for it.

## Notes

Pages without a game no longer download the engine. It starts with the first game or the Creator.
