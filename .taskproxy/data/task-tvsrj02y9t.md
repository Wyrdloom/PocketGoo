---
id: "tvsrj02y9t"
type: "task"
name: "Goo Mines: field generator and solver"
tags:
  - "status:in-review"
  - "solution:goo-mines-clear-the-field-without-stepping-in-goo"
  - "puzzle"
order: "zzV1"
created: "2026-12-23T04:19:25Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

Make a field around the first press, and keep only fields a solver can finish without a guess. It is made after the first press, so scripts need a way to ask for a puzzle while playing.

## Notes

Tested over many seeds in `engine/tests/kit.rs`.
