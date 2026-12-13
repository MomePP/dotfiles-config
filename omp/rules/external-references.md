---
description: References to other repos or people; read before publishing a commit message, PR, MR, issue, comment, release or tag
condition: '\bgit(\s+-[Cc]\s*\S+)*\s+(commit|tag\s+-[asm])|\b(gh|glab) (pr|mr|issue|release) (create|edit|comment|note|update|review)|gh api .*(-X\s*(POST|PATCH)|--method\s*(POST|PATCH)|\s-f\s|--field|graphql)|glab api .*(notes|merge_requests|issues|releases)|\.commit\('
repeatMode: after-gap
scope: "tool:bash, tool:eval"
---

Ask the owner before publishing text that holds any of these; a link adds a
"mentioned this" line to that item's timeline under the owner's account,
and editing it out later does not remove it:

- an issue, PR, MR or commit in another repository, in any form
  (`owner/repo#123`, `group/project!45`, `owner/repo@sha`, a full URL);
- an `@`-mention of a person, team or bot;
- a closing keyword aimed at another repository (`Fixes owner/repo#123`).

This covers commit messages (published on push), PR and MR titles and
descriptions, review and issue comments, release notes and tag messages.
Write the text without the reference, name each one you want to add and
where in the report, and add it only after a yes. References inside the same
repository, and a project's name in plain words, need no question. On GitHub
a bare `#104` links issue 104 of the repository you are writing in. Files in
a repository and replies in the session may hold any link.
