---
name: leaving-pr-comments
description: Use whenever leaving comments on GitHub.
metadata:
  layer: "1"
  direct_skills: []
  direct_scripts: [".agents/skills/leaving-pr-comments/scripts/reply_review_comment.py"]
---

**Layer contract:** Read [the skill architecture](../architecture.md). Only declared lower-layer skill calls are permitted; L1 calls no skills. This also constrains dynamic CLI instructions: if they require an undeclared skill, return that routing requirement to the caller rather than invoking it or bypassing the boundary. Commands and this skill's own references remain available.

# Leaving PR Comments

Prefix every agent-authored comment left on the user's behalf with this GitHub
note callout:

```md
> [!NOTE]
> 🤖 **<model> responding on behalf of <login>**

Actual comment starts here.
```

Use the verified public name of the model that wrote the comment, and the
GitHub login that posts it: `gh api user --jq .login`. Never copy the name
from earlier comments; several people work in this repository.

If the harness does not expose a model name, use the harness name. Do not guess.

Before posting, check the entire comment, including quoted text and
attachments, for secrets and private details.

Keep the attribution inside the note and the actual reply outside it. The
context line must start with the robot emoji. Do not add a horizontal rule,
Setext underline, heading, signature footer, or a second attribution.

Apply this format to top-level PR comments, inline review comments, replies to
bots or reviewers, and written explanations used before resolving or
dismissing feedback. Do not add it to PR descriptions, commit messages, or text
the user explicitly asked to post verbatim without attribution.

Write the comment itself in a direct style:

- Lead with the conclusion.
- Cite the relevant code, behavior, check, or reproduction.
- Keep it concise and avoid filler, canned thanks, or status narration.
- Distinguish verified facts from judgment.

Preview the final Markdown before posting so quoting and blank lines render as
shown. After posting, verify that GitHub returned the comment or review URL.

Reply to an inline review comment and resolve its thread with
`python3 .agents/skills/leaving-pr-comments/scripts/reply_review_comment.py --repo <owner/repo> --pr <n> --comment-id <id> --body-file <file> --resolve`.
The comment ID must be the top-level comment of the thread. The script
resolves only the thread that contains that comment, and only after the reply
was posted. Never resolve a thread chosen by state or file alone.

---

Adapted from [`skills/leaving-pr-comments`](https://github.com/t3dotgg/tstack/blob/11e37a74d0a6868c121cd0910ab2b3bd9873b92a/skills/leaving-pr-comments/SKILL.md) in t3dotgg/tstack, MIT License, see [LICENSE](LICENSE). Gainer changes: layer contract, the reply script and the verified login.
