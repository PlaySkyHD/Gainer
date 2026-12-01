---
name: full-stop
description: Trigger this if the user says 'full stop', even as a closing "Full stop." that reads like emphasis.
metadata:
  layer: "4"
  direct_skills: ["full-send"]
  direct_scripts: ["scripts/pr_wait.py"]
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Full Stop

Do the same work as `full-send`, but stop with the PR ready for the user to merge.
Never merge it.

Read [full-send](../full-send/SKILL.md) and follow its workflow, proof rules,
review, and babysitting steps. An explicit "full stop" request authorizes that
work without a separate "full send" request. That includes full-send's
testing permission. A "full stop" request is the permission for the test
methods Proof needs, even when a project file says to ask first, for
example before computer use. Use those methods directly. Its merge
permission does not apply. The overrides below take precedence.

## No merging

You may commit, push, merge `origin/main` into this task's branch, and fix
conflicts. Never rebase or force-push it. Never merge, enable auto-merge, enter
a merge queue, push to the default branch, bypass branch protection, or
delegate those actions.

Disable existing auto-merge and remove the PR from any merge queue before
work begins; check again before each push. Report these changes. If you
cannot prevent automatic merging, report the blocker before proceeding.

## Stop at the gate

Use full-send's merge gate as the readiness check. Replace its merge and
final report steps with a handoff. Proof and review must cover the final diff;
recheck behavior changes and meaningful conflict fixes before handoff.

Fetch the target branch and check the live PR's head, base, checks, reviews,
and mergeability. `python3 scripts/pr_wait.py <pr> --once` must exit 0 on the
head you hand off. Confirm it is open, not a draft, and not set to merge
without the user. If someone else merged it, report that instead.

- **Ready to merge:** the merge gate passes. Leave the PR open and unmerged.
- **Waiting for required approval:** only human approval remains. Confirm
  that this is the actual blocker.
- **Blocked:** explain what prevents readiness, what you tried, and what is
  needed. Follow full-send's rules for asking the user.

In T3 Code, call `unwatch_pull_request` before the handoff or a question.
Report the PR link, final head, verdict, proof, reviewer outcome, and remaining
risks. State whether the PR is still open and unmerged.

---

Adapted from [`skills/full-stop`](https://github.com/t3dotgg/tstack/blob/11e37a74d0a6868c121cd0910ab2b3bd9873b92a/skills/full-stop/SKILL.md) in t3dotgg/tstack, MIT License, see [LICENSE](LICENSE). Gainer changes: layer contract; merging `origin/main` instead of rebasing and force-pushing; the gate check before the handoff.
