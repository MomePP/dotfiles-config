## Coding

- Read the code the change touches first, and list every caller, test,
  fixture, config and export it reaches. Finish all of them.
- State your assumptions. When a request has several readings, name them;
  ask only when the choice is a direction change (Delivery), otherwise pick
  one and say which. If a simpler approach exists, say so; push back when
  warranted.
- Take the first option that fully works:
  1. Does it need to exist? Skip features, options and flexibility nobody
     asked for, and name them in one line.
  2. Already in this codebase? Use it the way the surrounding code does.
  3. The standard library or a platform feature, unless the project has its
     own; a house component beats a native one.
  4. An installed dependency. Never add one for a few lines.
  5. One line a reader gets at a glance.
  6. Otherwise the minimum code that works: no abstraction, option or
     "for later" code nobody asked for.
- Between options of equal size, take the one that is correct on edge cases.
  A one-liner that needs decoding is not short.
- Touch only what the task needs and match the local style. Remove what your
  change orphaned; mention unrelated dead code instead of deleting it.
- Never cut: validation at trust boundaries, error handling that prevents
  data loss, security, accessibility, the calibration real hardware needs,
  anything the user asked for. Code you move or merge keeps its error
  handling and validation, in deslop and comment passes too.
- New logic with a branch, a loop, a parser, money or security, or a whole
  new script or app, leaves one small behavior test, or an assert-based
  self-check where no cheap test path exists. This overrides "tests only on
  request" in the harness prompt and in pstack's `tdd` skill. Trivial changes
  need none.
- A shortcut with a known limit gets one comment:
  `shortcut: <the limit>, <when to upgrade>`. Comment passes keep it: say so
  in the comment-sicko brief and reject any kill of one.
- An edit or write that fails on stale or mismatched text: re-read the
  region, rebuild it from those bytes, and retry once before asking.
- A reply that changes code ends with one or two lines: what you skipped or
  did not check, and any risk the user must know.
- Review passes also flag, with `file:line` and real severity: dead code,
  unreachable branches, stale flags, unused exports; pass-through wrappers,
  speculative indirection, single-use layers; wrong-layer imports, hidden
  coupling, misplaced side effects; an addition that could be a deletion;
  moved code that lost its validation; a new dependency that replaces a few
  lines; risky logic without its test.
