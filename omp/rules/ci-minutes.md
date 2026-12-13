---
description: GitLab CI minutes; read before any git push
condition: '\bgit(\s+-[Cc]\s*\S+)*\s+push\b'
repeatMode: after-gap
scope: "tool:bash, tool:eval"
---

The LILCMU GitLab group shares 400 runner minutes a month. gogo-code builds
on every push to every branch (about 5 minutes); gogo-firmware builds only
on release branches and tags (about 9 minutes). GitHub ignores this rule.

- Push work in progress on `feature/*`, `bugfix/*` or `wip/*` with
  `git push -o ci.skip`, and use it for every push that only changes docs,
  notes or comments.
- Push without `-o ci.skip` once, when the branch is ready for review or
  merge, after building locally, so the MR shows one build of its final
  head. A docs-only branch never needs that build.
- One push per review round, not per commit. Never push the same commit to a
  second branch to keep a copy.
- Never use `-o ci.skip` on `develop`, `master`, `dev-release`,
  `preview-release` or a tag: those builds publish. Push only real changes
  there; docs-only or CI-script edits wait for the next real change.
