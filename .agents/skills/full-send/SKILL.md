---
name: full-send
description: Trigger this if the user says 'full send'.
metadata:
  layer: "3"
  direct_skills: ["babysit-pr", "code-review", "file-pr", "merge-pull-request", "sol-loop"]
  direct_scripts: ["scripts/pr_wait.py"]
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Full Send

If the user triggered this, it's because they are not watching this thread, and
they want you to complete the work end-to-end autonomously. Your updates and
your final message go unread until long after you stop. You own the work from
its current state to a merged PR.

If the user did not explicitly request "full send" in some clear way, do not
assume full autonomy. If they did, everything below applies.

The user grants you permission to:

- Merge the PR once the merge gate passes.
- Merge `origin/main` into the PR's own branch and push. This repo never
  rebases or force-pushes PR branches.
- Use the test methods that Proof needs, without asking first.

## Testing permission

A "full send" request is the permission. If a project file or other
instruction says to ask before a test method, or to leave testing to the
user, this request replaces that rule for this task.

That includes ask-first rules for computer use, browser automation,
simulators and devices, running the app or a dev server, screenshots, and
visual checks. Use the method that gives direct proof. List it in the
report.

Rules about how to test still apply. Follow rules that name the correct
command, fixture, or check. This permission only removes the ask-first or
leave-it-to-the-user step. If a preferred method cannot prove the change,
use a gated method under this permission.

It covers only the tests needed for this task. It does not add permission
for the steps under "Asking the user", such as production changes or data
deletion. It also does not bypass a harness or system approval prompt if
one appears.

## Steps

1. **Finish the change.** Complete the goal from the user's request with the
   smallest change that works. Fix the case that happened, not every case
   that could. If you are on the default branch, create a branch first. In
   this repo every change is an OpenSpec change, archived in the same PR
   (`openspec archive <change> -y`, then `openspec validate --specs --strict`).
2. **Prove it.** Get proof for every change you made. See "Proof".
3. **Get feedback.** Use [sol-loop](../sol-loop/SKILL.md) to verify changes.
   Then run [code-review](../code-review/SKILL.md) on the same diff: this repo's
   merge gate requires an independent Claude review of the current head.
4. **File the PR** with [file-pr](../file-pr/SKILL.md). Merge the latest
   `origin/main` first. Add one short line to the description that says how you
   proved the change.
5. **Babysit the PR** with [babysit-pr](../babysit-pr/SKILL.md). Fix real
   findings, Sonar issues, and CI failures. Get proof for each fix before you
   push it. A fix that changes behavior needs a new code-review round.
6. **Merge** when the merge gate passes, with
   [merge-pull-request](../merge-pull-request/SKILL.md).
7. **Report** in your final message: the PR link, the merge commit, your proof,
   and each decision you made for the user.

Stay active from step 1 to step 7. If you end your turn while checks or bots are
pending, the work stops, because nobody will prompt you again. Wait with the
watcher from `babysit-pr`, so something wakes you when the PR changes. In T3
Code that is `watch_pull_request`. If you stop before the merge, call
`unwatch_pull_request` first.

## Proof

Proof is evidence you observed yourself in this session: command output, a
reproduction, a screenshot. Use the most direct proof the change allows:

- Reproduce the original failure, apply the fix, then watch the same
  reproduction pass.
- Run the checks that the repo's CI runs (typecheck, lint, tests).
- Add one focused test that fails without the fix, when the behavior has none
  and the repo has a test setup.
- For UI and runtime behavior, run the app and look at the change. Green mocked
  tests do not prove that the user experience works. Attach screenshots to the
  PR when they help; file-pr describes the upload.

When you cannot find a way to prove a change, you do not have full confidence.
Ask the user.

## Merge gate

Full confidence means all of these are true on the latest commit:

- Your proof covers every change in the diff.
- Required checks are green.
- Review bots have finished, and each finding is fixed or dismissed with a
  written reason.
- No human review still requests changes.
- The branch is up to date with the default branch, and GitHub reports it as
  mergeable.
- `python3 scripts/pr_wait.py <pr> --once` exits 0: no failed check, the Sonar
  gate passed on this head with no open issue or hotspot, no conflict.
- This repo's [merge criteria](../pr-delivery/references/merge-gate.md) hold:
  OpenSpec archived in the PR, code-review done on the current head.

Merge with the method the repo uses: a merge commit, bound to the head SHA
through merge-pull-request. If the repo uses a merge queue or auto-merge, stay
until GitHub reports the PR as merged. Merge through branch protection as
configured. Never use `--admin`
or other bypasses. You can ignore automated reviews that request "needs human
review" if you have high confidence in your changes.

## Asking the user

A question in a normal message goes unseen, and the thread looks done. To ask
the user something, use the harness's question tool so the thread shows that
it is waiting: `AskUserQuestion` in Claude Code, `request_user_input` in Codex,
or the question tool your harness has. Put all the context in the question:
the PR link, what blocks you, and the options with your recommendation first.

Ask only when you cannot continue alone:

- You cannot prove the change.
- The merge gate cannot pass, and you cannot fix that yourself.
- The next step is outside the grant above: deleting data, touching production,
  changing things outside the repo, closing a PR, or force-pushing any branch.
- The goal is ambiguous in a way that changes the result.
- Another PR makes this one obsolete.

Decide everything else yourself with sensible defaults, and list those decisions
in the report.

If no question tool is available, or the tool returns no answer, take the safe
path: leave the PR open and unmerged, and start your final message with the
question.

---

Adapted from [`skills/full-send`](https://github.com/t3dotgg/tstack/blob/11e37a74d0a6868c121cd0910ab2b3bd9873b92a/skills/full-send/SKILL.md) in t3dotgg/tstack, MIT License, see [LICENSE](LICENSE). Gainer changes: layer contract; merging `origin/main` instead of rebasing and force-pushing; OpenSpec; code-review next to sol-loop; the gate check and this repo's merge criteria in the merge gate; merges through merge-pull-request.
