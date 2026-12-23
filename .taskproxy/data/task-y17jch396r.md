---
id: "y17jch396r"
type: "task"
name: "Slime Trail: puzzle generator and solver"
tags:
  - "status:in-review"
  - "solution:slime-trail-one-path-through-every-cell"
  - "puzzle"
order: "YG"
created: "2026-12-23T04:03:46Z"
updated: "2026-12-23T04:03:46Z"
---

## Summary

Make a random path through every cell, number some stops along it, then add stops or walls until the solver finds a single solution. Larger boards need a solver that rules out dead ends early.

## Notes

Tested over many seeds in `engine/tests/kit.rs`.
