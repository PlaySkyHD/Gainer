---
name: gainer-review
description: Review rules of the Gainer repo. Use when reviewing a diff, branch or pull request in this repository, before writing review findings.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: []
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Gainer Review

Dieser Skill liefert die Repository-Regeln. Das unabhängige Claude-Code-Review wird vom höheren Workflow über dessen separaten code-review-Einstieg ausgeführt; dieser L1-Skill ruft ihn nicht selbst auf und ersetzt ihn nicht.

1. Read `.agents/instructions/code-review.instructions.md`. It defines what counts as a finding, the severity model, the output and the OpenSpec checks.
2. Read `security.instructions.md` and every other instruction in `.agents/instructions/` whose `paths:` match a changed file (for example `backend` for `src/` and `tests/`, `mobile` and `ios` for `apps/mobile/`, `sync` for sync code). They hold the repo-specific pitfalls.
3. Read the skill that owns a changed workflow when the diff touches `.agents/skills/`.
4. Read a pull request or branch without changing the working tree: `gh pr diff <n>`, `git diff origin/main...origin/<branch>` and `git show origin/<branch>:<path>`. Never run `git checkout`, `git switch` or `git worktree` in the caller's directory; it holds the caller's own branch and uncommitted work (PR #277 review).

When another review skill or command sets the output format (for example a findings tool), keep that format and use these files for what to check and how to rate severity.
