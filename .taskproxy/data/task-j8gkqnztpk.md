---
id: "j8gkqnztpk"
type: "task"
name: "Loners: puzzle generator and solver"
tags:
  - "status:in-review"
  - "solution:loners-one-in-every-row-column-and-color"
  - "puzzle"
order: "gQ"
created: "2026-12-23T04:03:46Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

Makes boards from 5 to 10 a side with exactly one solution (about 10 ms for 7 by 7). Still to do: a solver that uses only a person's deductions, so no board needs a guess, which also rates difficulty and gives hints.

## Notes

Tested over many seeds in `engine/tests/kit.rs`.
