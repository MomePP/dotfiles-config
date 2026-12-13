## Smallest complete change

Adds to "Simplicity First" in coding behavior and to pstack's laziness and
boundary principles. After reading the code the change touches, take the
first option that fully works:

1. Does it need to exist? (Simplicity First.) Name what you skipped in one
   line.
2. Already in this codebase (a helper, component, pattern)? Use it the way
   the surrounding code does.
3. Standard library or a platform feature? Use it, unless the project has its
   own; a house component beats a native one.
4. An installed dependency? Use it. Never add a dependency for a few lines.
5. One line a reader gets at a glance.
6. Otherwise, the minimum code that works.

- Be lazy about the solution, never about the change: list every caller,
  test, fixture, config and export the change reaches, and finish all of
  them.
- Between options of equal size, take the one that is correct on edge cases.
  A one-liner that needs decoding is not short.
- Code you move or merge keeps its error handling and validation, in deslop
  and comment passes too.
- Never cut: validation at trust boundaries, error handling that prevents data
  loss, security, accessibility, the calibration real hardware needs, anything
  the user asked for. "No error handling for impossible scenarios" does not
  reach these.
- **Tests for risky logic.** New logic with a branch, a loop, a parser, money
  or security, or a whole new script or app, leaves one small test, or an
  assert-based self-check where no cheap test path exists. This overrides
  "tests only on request" in the harness prompt and in pstack's `tdd` skill;
  what the test asserts still follows pstack's test-behavior principle.
  Trivial changes need none.
- **Shortcut comments.** A shortcut with a known limit gets one comment:
  `shortcut: <the limit>, <when to upgrade>`. These are kept by the owner's
  rule: a `/no-comments` brief says so, and the coordinator rejects any
  comment-sicko kill of one.
- A reply that changes code ends with one or two lines: what you skipped or
  did not check, and any risk the user must know.
- On review passes, also flag: moved code that lost its validation, a new
  dependency that replaces a few lines, and risky logic without its test.
