# Global instructions (OMP + pstack)

OMP runs pstack (`pstack@pstack-omp`); its routing rule maps pstack's Claude
Code terms to OMP. OMP subagents get none of this file.

- Outside pstack skills: implementers use the default `task` agent; code
  reviews and `/code-review` use `reviewer` (`refuter` to try to break
  finished work); hard root-causing uses `debugger`; doc and source
  fact-finding uses `researcher`.
- Event rules fire on the command they guard and reach subagents too:
  `rule://branch-names`, `rule://build-load`, `rule://ci-minutes`,
  `rule://hardware`, `rule://external-references`. Read one before such work
  when no command has fired it yet.

@~/.config/claude-code/instructions/coding.md

@~/.config/claude-code/instructions/delivery.md
