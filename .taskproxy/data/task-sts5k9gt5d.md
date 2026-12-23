---
id: "sts5k9gt5d"
type: "task"
name: "Run scripts away from the page"
tags:
  - "status:in-review"
  - "solution:fabric-engine-web-a-2d-engine-for-games-made-of-data"
  - "engine"
order: "0S1"
created: "2026-12-23T04:19:25Z"
updated: "2026-12-23T04:19:25Z"
---

## Summary

Scripts run on the page now, held by step limits. Before anyone else's games are played, run them in a worker, so a slow script can never freeze the page, and check the sandbox as an attacker would.

## Notes

Each game runs in its own worker, rules, script, and drawing all in Rust. A game that hangs is stopped without freezing the page.
