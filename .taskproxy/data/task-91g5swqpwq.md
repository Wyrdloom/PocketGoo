---
id: "91g5swqpwq"
type: "task"
name: "Sudoku: puzzle generator and solver"
tags:
  - "status:in-review"
  - "solution:sudoku-the-full-9-by-9-game"
  - "puzzle"
order: "oZ"
created: "2026-12-23T04:03:46Z"
updated: "2026-12-23T04:03:46Z"
---

## Summary

One generator for both sizes (9 by 9 with 3 by 3 boxes, 6 by 6 with 3 by 2 boxes): fill a grid, remove digits while the solution stays unique, and rate difficulty by the solving steps needed, not by how many digits are given.

## Notes

Tested over many seeds in `engine/tests/kit.rs`.
