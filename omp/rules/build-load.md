---
description: Heavy jobs on this Mac (builds, emulators, compiling test suites); read before starting one
condition: '(^|[;&|(]\s*|"command":\s*")make\b|\b(pio|platformio) (run|check|test)|cmake --build|cargo (build|test|run|check|clippy)|\bninja\b|idf\.py|xcodebuild|swift build|\bgradlew?\b|cppcheck|render\w*\.(sh|mjs)'
repeatMode: after-gap
scope: "tool:bash, tool:eval"
---

At most two heavy jobs run at once on this Mac (M5, 32 GB). Heavy: any
firmware or C++ build (`pio run`, `pio check`, `cmake --build`, `make`,
`cargo build`), any render or emulator run, any full test suite that
compiles. Run each in one of the two shared slots, slot 1 if free, else wait
for slot 2:

```bash
flock -n -E 75 /tmp/gogo-build.flock <command>; [ $? -eq 75 ] && flock /tmp/gogo-build-2.flock <command>
```

- A slot frees itself when its command ends or dies. `flock` is the OMP
  shell builtin; call it from the tool shell around a script, never inside
  a script run with `bash script.sh`. Where `flock` is missing (Claude Code),
  run one heavy job at a time instead.
- Cap each build at 2 jobs: `pio run -j 2`, `make -j2`,
  `cmake --build . -j 2`, `cargo build -j 2`.
- Host tests that compile one file, a lint, or a single `g++` need no slot.
- Never hold a slot across a wait, a sleep or a question to the user; batch
  checks so you take a slot once.
