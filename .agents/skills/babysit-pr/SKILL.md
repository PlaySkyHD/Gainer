---
name: babysit-pr
description: Monitor a pull request through review and CI. Use when the user asks to monitor, watch, or babysit a PR.
metadata:
  layer: "2"
  direct_skills: ["leaving-pr-comments", "merge-pull-request"]
  direct_scripts: ["scripts/pr_wait.py"]
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Babysit PR

Many repos have AI review bots. They're helpful, even if they are not always
right.

## Waiting

Never write your own watcher, polling loop, or `sleep` loop. Use one watcher
per PR: `watch_pull_request` in T3 Code, `scripts/pr_wait.py` everywhere else.
Never run both on the same PR. Every watcher on a GitHub account shares one
rate limit.

### The gate check: `pr_wait.py --once`

After every wake, after every push has finished its checks, and before you
call the PR ready, run this from the repository root:

```bash
python3 scripts/pr_wait.py <pr> --once
```

It reads the PR head and reports, one `action:` line each, every failed check
(CI and Sonar), the Sonar gate with each open issue and hotspot for exactly
this head, a merge conflict, a branch behind `main`, open change requests, and
new comments from people and review bots. `pending:` lines name what is still
running, including a Sonar analysis that has not reached the head yet.
`info:` lines show how far `main` moved, which of this PR's files it
touched, and Gitar summary comments that need nothing: a CI analysis while no
check failed, an approval without open findings, a free plan or monthly limit
notice without a review (it does not count as one), or a progress spinner with
no open finding below it. A running Gitar check is info too; a failed one is
an `action:` line. Exit codes: 0 ready or merged, 1 action needed, 2 not
readable, 3 still pending.

Never wait for Gitar. After a fix push its spinner may still stand above the
old finding, which the script reports as `action:`. Once that finding is fixed
or judged with a reason at the new head, recheck with the `--since` value the
report names.

Handle every `action:` line before you report or wait again. Do not report the
PR as ready unless this check exits 0 on the current head.

### In T3 Code: `watch_pull_request`

Handle the existing checks and comments first (run the gate check). Then call
`watch_pull_request` and end your turn. T3 Code wakes you with a message when
a check fails, the required checks pass, someone comments or reviews, or the
branch conflicts.

- **Only the thread that owns the PR watches it.** If you are a delegated
  child task (a reviewer, a Sol round, any `delegate_task` child), never call
  `watch_pull_request`. The parent owns the PR. Do not watch PRs you are not
  working on.
- **A wake is news, not a merge decision.** Run the gate check, then check
  the merge gate yourself. Sonar reports after CI, so a wake on green checks
  can come before Sonar has analysed the head.
- **Unwatch when you hand off.** A watched thread stays in Working and out of
  the user's inbox. When you stop (ready, blocked, or asking the user a question),
  call `unwatch_pull_request` first. A merge or close ends the watch on its
  own.
- **"Stopped watching, could not read it"** usually means GitHub's rate limit
  is used up. Run `gh api rate_limit --jq .resources.graphql` before you
  watch again. If `remaining` is near 0, wait for `reset` with one background
  command, then watch again. Never watch again in a tight loop.

### Everywhere else: `pr_wait.py`

Before the first wait, note the current UTC time as the cursor
(`date -u +%Y-%m-%dT%H:%M:%SZ`) and pass it to every run. Without `--since`,
each run counts only comments newer than its own start and loses the ones that
arrived in between. Move the cursor only to the `--since` value of a report
whose comments you handled; a later start time, a timeout or a new head does
not replace it.

Wait with the same script from the repository root, as one background command
(`run_in_background` in Claude Code), and wait for it through the handle the
environment returns:

```bash
python3 scripts/pr_wait.py <pr> --timeout 110 --since <cursor>
```

It polls every minute and ends at the first `action:` line or when the PR is
ready or merged. It then prints the same report as the gate check, so the wake
carries everything you need. At the timeout it exits 3 with the pending list;
that is never ready.

If you must stay active instead, run short bounded foreground runs with
`--timeout <minutes> --interval <seconds> --since <cursor>`; `--timeout` counts
whole minutes, `--interval` seconds. Pauses stop at the timeout, then at most
one closing snapshot read follows, whose network time varies. Keep the minutes
plus that read within your tool call's time limit, as in watch-pull-request's
foreground path. If you do not know that limit, use
`--timeout 1 --interval 30`. If neither is possible, run `--once --since <cursor>` and
hand back the waiting state with cursor and head.

Never find the watcher with `pgrep -f` or `ps` to loop or `tail --pid` on it:
your own shell's command line contains the pattern, so the wait never ends.
Start it again after you push, after you handle an exit 1, and after a resume.
Run only one watcher per PR.

With either watcher: when an event needs no action, end your turn without a
message. Never post or say "still waiting".

## GitHub rate limits

`gh pr create`, `gh pr view`, and `gh pr checks` use GraphQL. When GraphQL is
used up, the REST limit is separate and usually still has room. Use
`gh api repos/<owner>/<repo>/pulls/<n>` to read a PR, and
`gh api repos/<owner>/<repo>/commits/<sha>/check-runs` for checks.

## Reviews

Only act on checks and comments newer than the latest push. Verify every bot
finding against the source before changing code.

This repo has no AI review bots. Sonar is the reviewer: its gate fails on any
new issue and on unreviewed security hotspots, for the backend and the app
project separately. Fix each Sonar issue at the line the gate check names, and
read the rule before you change code. Never mark a finding as accepted or false
positive in Sonar without asking the user. CodeQL alerts arrive as inline
comments from `github-advanced-security[bot]`; treat them like findings.

Fix real findings and CI failures, distinguish repository failures from
infrastructure flakes, and reply with a written reason when dismissing false
positives.

If a review bot leaves feedback you believe is not worth addressing, reply with
a written reason and resolve the comment. Use [leaving-pr-comments](../leaving-pr-comments/SKILL.md)
for every comment posted on the user's behalf.

Screenshots and videos help as well, when you have a way to upload them. In
this repo, images go to the `pr-assets` branch, never into the PR branch
([image-assets.md](../image-assets.md)).

Keep the PR at the size the user's goal needs. Review loops tend to grow a
PR one cheap-looking fix at a time. Fix real bugs in the intended case.
Decline the rest with a written reason, and list them as follow-ups:
unneeded tests, guards for edge cases that do not matter, extra integration
or compatibility, and small performance costs. Prefer the fix that deletes or
narrows code.

## Base branch and merging

Keep an eye on changes to `main`. When they conflict or touch this PR's files,
merge `origin/main` into the branch, resolve conflicts, rerun the affected
checks, and push. Never rebase or force-push a PR branch in this repo. The gate
check reports conflicts, BEHIND, and which of this PR's files `main` changed.
`watch_pull_request` reports conflicts only, so run the gate check before you
call the PR ready.
If an overlapping PR makes this one obsolete, stop monitoring, report it to the
user, and ask before closing the PR unless closure was explicitly authorized.

If nothing has changed, stay quiet rather than posting filler comments. Stop
when the gate check exits 0 on the latest head. Merge only when the user
explicitly requested it, with [merge-pull-request](../merge-pull-request/SKILL.md);
otherwise report that the PR is ready. Right before a merge, run `git fetch` and
check the PR again. Never merge when it is BEHIND or DIRTY, or when base commits
that landed after the last green run touch this PR's files. Merge `origin/main`,
push, and wait for green again.

---

Adapted from [`skills/babysit-pr`](https://github.com/t3dotgg/tstack/blob/11e37a74d0a6868c121cd0910ab2b3bd9873b92a/skills/babysit-pr/SKILL.md) in t3dotgg/tstack, MIT License, see [LICENSE](LICENSE). Gainer changes: layer contract; `scripts/pr_wait.py` replaces tstack's `pr-wait` and adds Sonar, with a gate check after every wake; Sonar and CodeQL instead of Greptile, Macroscope and CodeRabbit; merging `origin/main` instead of rebasing; merges through merge-pull-request.
