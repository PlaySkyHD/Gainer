---
name: file-pr
description: File a concise pull request for an already prepared branch as a standalone request. Use when the user asks to file, open, or create a PR for existing work. Implementation requests that also want a PR go through deliver-issue; issue delivery uses create-pull-request instead.
metadata:
  layer: "2"
  direct_skills: ["create-issue", "leaving-pr-comments"]
  direct_scripts: [".agents/skills/create-pull-request/scripts/issue_linkage.py", "apps/mobile/tool/preview_goldens.sh"]
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# File PR

This skill files a standalone PR for a branch that is already prepared. If the
PR is only the last step of an ongoing implementation or issue request, do not
file it: return the routing correction to the caller, pointing to the section
"Workflow-Auswahl" in the skill architecture. Do not start issue delivery from
here. A call from full-send as its own filing step is a standalone filing.

Before filing, check whether a PR for this branch already exists. Review the
diff locally against the base branch (usually `origin/main`) to make sure its
contents match the goal.

PR titles usually become commit messages, so follow the repository's title
conventions. Look at recently merged PRs and Git history for examples. Prefer a
concise, human-readable title that explains why the change matters:

BAD

> ❌ perf(server): negotiate permessage-deflate on the websocket

GOOD

> ✅ perf(server): cut websocket frame size by 70%+ with gzipping

Open the description with a simple explanation of the problem based on the
user's original prompt, then briefly explain the solution. Do not lead with an
implementation inventory:

BAD

> ❌ Removed implicit workspace carry-over from every "new thread" entry point (cmd+n / cmd+shift+o, sidebar v1/v2 buttons, command palette). New threads inherit only the project from context; branch, worktree, and env mode always come from the configured defaults. Deleted buildContextualThreadOptions, startNewThreadInProjectFromContext, and the v1 sidebar's seed-context machinery.

GOOD

> ✅ My "new worktree" default was ignored when starting new threads on existing worktrees. Super unintuitive. Now your preferences always apply.

End the description with the public model name and harness that made the
changes, for example `Created with <model> in <harness>.` Include subagent
models that wrote part of the change. Use the model name the harness reports.
If model identity is unavailable, name the harness without guessing a model.

## Screenshots

Add screenshots when the PR changes something visible in the app: a screen,
sheet, layout, or state. Skip them for backend, CI, agent, and refactoring
changes. One to three images are enough. For a change to existing UI, show
before and after.

This repo is public, and an uploaded image stays public even after you delete
it. Use test or fixture data only, never a real account. Look at every image
before you upload it and check it for real fitness data, names, email
addresses, tokens, and notifications.

- Prefer a simulator or emulator with a test account, captured through the T3
  device tools when available. The user judges the app on the device.
- Otherwise render readable golden previews with
  `cd apps/mobile && tool/preview_goldens.sh test/ui/<area>`. The PNGs land in
  `apps/mobile/test/zz_preview/`. Copy the ones you need out of the repo, then
  run `rm -rf test/zz_preview`.

GitHub has no API for uploading images into a PR description. Push them to the
`pr-assets` branch instead. It holds only images, is never merged, and starts
no CI. Run this from the PR's worktree. It does not touch the checkout or the
index:

```bash
set -euo pipefail
branch=$(git branch --show-current)
shots=(/abs/path/before.png /abs/path/after.png)
tmp=$(mktemp -d); export GIT_INDEX_FILE="$tmp/index"
parent=$(git ls-remote origin refs/heads/pr-assets | cut -f1)
if [[ -n $parent ]]; then git fetch -q origin pr-assets; git read-tree "$parent"; fi
for f in "${shots[@]}"; do
  git update-index --add --cacheinfo "100644,$(git hash-object -w "$f"),$branch/$(basename "$f")"
done
commit=$(git commit-tree "$(git write-tree)" ${parent:+-p "$parent"} -m "chore: screenshots for $branch")
unset GIT_INDEX_FILE; rm -rf "$tmp"
git push origin "$commit:refs/heads/pr-assets"
echo "https://raw.githubusercontent.com/PlaySkyHD/Gainer/$commit/$branch/"
```

If the push is rejected because someone else pushed first, run the block again.
Append each file name to the printed URL. The URL is pinned to the commit, so
later uploads cannot change it. Put the images after the problem and solution
text:

```markdown
| Before | After |
| --- | --- |
| <img src="https://raw.githubusercontent.com/PlaySkyHD/Gainer/<commit>/<branch>/before.png" width="300"> | <img src="https://raw.githubusercontent.com/PlaySkyHD/Gainer/<commit>/<branch>/after.png" width="300"> |
```

## Submit

Before submission, check the title, description, quotes, and attachments for
secrets and private details.

Every PR against `main` needs a linked issue, or the required `Issue linkage`
check fails. Without a matching issue, create one first with
[create-issue](../create-issue/SKILL.md). This applies to standalone PRs only;
an issue created here does not replace issue delivery for implementation work.
Reference it as `Issue: #<n>` in the body, not with `Fixes`. After opening the PR, link it:

```bash
python3 .agents/skills/create-pull-request/scripts/issue_linkage.py link --repo <owner/repo> --pr <pr> --issue <n>
```

The link closes the issue on merge, so a partial change links a matching
sub-issue, never an unfinished parent. The check may have run before the link.
Find its run with `gh run list --repo <owner/repo> --workflow issue-linkage.yml
--event pull_request --commit <head> --limit 1 --json databaseId,status,conclusion`,
wait with `gh run watch <id> --repo <owner/repo>`, and rerun it with
`gh run rerun <id> --repo <owner/repo>` unless it ended in `success`.
If the run ended in `startup_failure` or GitHub refuses the rerun, it started
no job and left no check at the head; dispatch the check instead with
`gh workflow run issue-linkage.yml --repo <owner/repo> --ref main -f pr_number=<pr>`.
Only dispatch then or when the head has no `pull_request` run at all,
because a dispatch cancels a running PR run. The check belongs to one head:
repeat these steps after every push.

Open a real PR rather than a draft so review bots run. If `gh pr create` fails
because the GraphQL rate limit is used up, open it through REST with
`gh api repos/<owner>/<repo>/pulls -f title=... -f head=... -f base=... -F body=@<file>`.
If the user also asked to babysit it, hand back to the caller, which continues
with babysit-pr (pr-delivery during issue delivery).

Do not post a follow-up PR comment unless it serves the user's request. When a
comment is needed, use [leaving-pr-comments](../leaving-pr-comments/SKILL.md).

---

Adapted from [`skills/file-pr`](https://github.com/t3dotgg/tstack/blob/11e37a74d0a6868c121cd0910ab2b3bd9873b92a/skills/file-pr/SKILL.md)
in t3dotgg/tstack, MIT License, see [LICENSE](LICENSE). Gainer changes: layer
contract, screenshots, issue linkage, a routing hand-back for implementation work,
and a hand-back to the caller instead of calling `babysit-pr`.
