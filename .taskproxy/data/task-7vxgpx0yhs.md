---
id: "7vxgpx0yhs"
type: "task"
name: "Gloop: puzzle generator and solver"
tags:
  - "status:in-review"
  - "solution:gloop-merge-matching-blobs-until-one-is-left"
  - "puzzle"
order: "Hw"
created: "2026-12-23T04:03:46Z"
updated: "2026-12-23T04:03:46Z"
---

## Summary

Build boards backward so they can always be finished: start from one blob, and repeatedly split a blob into two halves, one going to an empty neighbor. A solver measures difficulty by how many merge orders get stuck, and gives hints.

## Notes

Tested over many seeds in `engine/tests/kit.rs`.
