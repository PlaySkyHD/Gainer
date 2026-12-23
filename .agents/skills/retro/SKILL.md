---
name: retro
description: Retrospective after a completed domain skill or final abort, reporting evidenced agent-environment improvements as GitHub issues. Also use when explicitly requested.
metadata:
  layer: "3"
  direct_skills: ["create-issue", "link-issue-relations", "read-issue", "search-issue", "set-issue-status"]
  direct_scripts: ["scripts/agent-usage.py"]
---

# Retro

Before filing, use [search-issue](../search-issue/SKILL.md) with state=all and several cause/component queries across all labels. Prioritize agent-retro candidates, and include issues without that label so an already fixed cause is not filed again. Compare the actual cause and read candidate details through read-issue when needed. Reuse an open matching issue; do not refile an already fixed cause. Narrow incomplete searches; an API failure does not prove absence. Pass candidate URLs and the duplicate decision to create-issue.

New retro issues start in Backlog: verify/set through [set-issue-status](../set-issue-status/SKILL.md) after creation. Existing duplicates keep their status. The completed domain's issue retains its evidenced lifecycle state; finishing a retro does not close an unfulfilled issue. Follow [the issue lifecycle](../issue-lifecycle.md).

Read [the architecture](../architecture.md) and [the domain completion contract](../domain-completion.md). Layer 3; only declared lower skills may be called. Execute once per completed domain step or final domain abort, including idea creation and refinement without any PR. The authorized higher-layer caller or top-level session schedules this retro after the domain skill returns; lower layers never call upwards. PR creation and CI wake-ups alone are technical events, not extra retros. Use the supplied completion ID to avoid duplicate retros and consider only evidence not already handled by earlier retros. The domain/retro request authorizes filing its evidenced findings within the user's scope; never recursively refine or deliver those new issues.

Collect the deviations of all involved agents. Use [read-issue](../read-issue/SKILL.md) when inspecting existing retro issues and [create-issue](../create-issue/SKILL.md) for all new findings or duplicate comments. The sections below specify their required evidence and format.

You improve the **environment** for future agent runs: skills, rules, checks, tooling. You do not review the product code; `gainer-review` does that.

## Steps

Run the usage helper for every provider the thread used (Claude, Codex) and pass all of the thread's own transcripts in one call. Other runtimes use their available usage evidence; if none is exposed, or the helper reports a transcript without usage data, report the limitation without fabricating cost drivers or blocking the retro. Never inspect unrelated session transcripts, and never attribute one to the thread only because its working directory or date is similar.

1. **Collect evidence from this session.** Default to the current session, which is in your context. For another session, read its transcript under `~/.claude/projects/<repo-slug>/<session-id>.jsonl`. For questions about usage, quota or context size, run `python3 -I scripts/agent-usage.py ~/.claude/projects/<slug>/<session-id> [<codex-rollout>.jsonl ...]` (Claude path without `.jsonl`; `<slug>` is the session's working directory with every `/` and `.` replaced by `-` (find it with `ls ~/.claude/projects | grep <last path segment>`), for T3 worktrees the worktree path, see `ls ~/.claude/projects`; per transcript: provider, model, turns, context, cache rebuilds, share of the total, coverage) instead of reading transcripts. Codex transcripts are files under `~/.codex/sessions/` and, once archived, `~/.codex/archived_sessions/`; search both. The number of files found must match the number of Codex tasks the thread started, plus one if the thread itself ran in Codex; otherwise report the gap. As a subagent delegated through the Agent tool, pass only your own transcript `~/.claude/projects/<slug>/<session-id>/subagents/agent-<id>.jsonl`; find it with `grep -l '<completion ID>' ~/.claude/projects/<slug>/*/subagents/*.jsonl`, since you do not know your session ID; this search only lists file names and is the one permitted scan of other sessions' transcripts, so do not read the files it does not return. The session path also counts the parent session and all sibling subagents. If the search finds no file or more than one, state that limitation instead of reporting session totals. When matching usage evidence is available, report its three largest cost drivers (transcript, model, average context, rework rounds); otherwise state the limitation. Treat an evidenced driver above about 15 % as a candidate. Note each moment where the agent:
   - was corrected by the user or had to redo work,
   - searched long for a file, command, skill or fact,
   - followed a skill or rule that was wrong, outdated or contradicted the code,
   - needed a skill or rule that did not exist, or worked around a missing one,
   - made a mistake that a test, analyzer, formatter or CI job could have caught,
   - made an expensive or repeated tool call that a better tool or pointer would avoid,
   - copied boilerplate code, prompts or workflow text instead of reusing a maintained source,
   - repeatedly wrote temporary scripts or manually performed deterministic steps that a reusable script, generator or skill could handle,
   - lacked information (logs, server state, credentials flow) and had to guess or ask.
2. **Classify each candidate** with the categories below and pick the cheapest durable fix.
   - Include repeated work across all providers used in the session, not only the current agent's portion.
   - Search existing helpers and skills before proposing another. A script handles repeated deterministic operations; a skill guides decisions and invokes the script when useful. Keep shared boilerplate in one maintained source.
   - For a tooling gap, name the existing or proposed file, its inputs, observable output and validation. Prefer an automated check over another prose rule when the failure is mechanically detectable; keep semantic judgement in review.
   - Propose a helper only for repetition or a concrete failure observed in this session. Do not invent infrastructure for hypothetical future work or implement a new helper merely to conduct the retro; file the improvement as below.
3. **Drop weak candidates.** Keep only findings with a concrete moment from the session as evidence. Keep at most three, ordered by how much time or risk they cost. Before filing, confirm the suspected cause with a quick test: rerun the command, call the hook with sample JSON, or read the code location. If you cannot confirm it, drop the finding or mark it clearly as a hypothesis in the issue. A claim about Swift compiler behaviour (Swift on Linux cannot build the iOS code, only `swiftc -parse`) counts as confirmed only by a red CI run or by similar code that already builds on `main`; search for counterexamples first.
4. **Check the proposed text.** Write the Vorschlag so it can be applied as written; refinement checks it again before implementation, but do not rely on that.
   - Check every number, threshold, path, command and API name in it against the code (`graphify update .` if `graphify-out/graph.json` is missing, `graphify query`, then grep). Grep every type and member name and write members as `Type.Member` exactly as in the code (PR #232: `NutritionLabelScan.Create` does not exist, it is `NutritionLabelScanDraft.Create`).
   - When the Vorschlag depends on the behaviour of an external tool or action (e.g. `actions/upload-artifact`, `gh run download`, `flutter test --update-goldens`), prove it as in [refinement-readiness.md](../refinement-readiness.md): a short run with command, version and output, or the doc passage with its version. Otherwise mark that part of the issue as a hypothesis.
   - Check names and paths against `origin/main` (`git fetch origin`, `git grep <name> origin/main`). If they come from a still open PR, add a section **Abhängigkeit** to the body naming that PR and its issue, and after filing or adding evidence set the native `blocked-by` dependency on that issue through [link-issue-relations](../link-issue-relations/SKILL.md). If the PR has no issue, name only the PR.
   - Read the section the Vorschlag goes into. The new text must not contradict a neighbouring rule; if it overrides one, change that rule in the same Vorschlag (PR #232: new `sonnet` routing vs. existing `haiku` routing).
   - When the Vorschlag changes a script, command, workflow step or convention, find every other place that describes it (`git grep -n <script-command-or-term> origin/main -- . ':!openspec/changes/archive'`), including skills, instructions and READMEs, and check the Vorschlag against each. Archived OpenSpec changes are history and stay unchanged. Put a contradicting place into the same Vorschlag (#580: a `pr_wait.py` dispatch hint contradicted create-pull-request steps 2–4; #581: `apps/mobile/README.md` described the golden rule differently).
   - When the Vorschlag adds a rule for code or configuration, check it against every existing place the rule governs (e.g. `git grep -n 'ref:' origin/main -- .github/workflows` for a workflow rule). If existing code breaks the rule, narrow the rule or put that change into the same Vorschlag (#594: "ref only via `workflow_call`" would have broken the manual dispatch in `deploy.yml`).
   - Put a rule in one file and point to it from others (see Steering hygiene). If it must stand in two files, both get the same wording and scope.
   - When the Vorschlag makes a SKILL.md or a shared reference under `.agents/skills/` send agents to another SKILL.md for steps to follow, check `layers.json`: the linking skill, or for a reference every skill that links that reference, must list the target in `calls` (rule: `architecture.md`, "Abhängigkeitsregel"). `scripts/check_skill_layers.py` catches this only for links inside a SKILL.md. Otherwise put the shared steps into a reference file under `.agents/skills/` and link that instead (#871: upload block for `pr-assets`; #899: rule in `refinement-readiness.md`). A pointer for orientation only is no call.
   - A value that holds for one widget, endpoint or job only is written with that scope.
   - The Vorschlag contains no host paths and no steps for one machine or agent environment (rule in `.agents/instructions/agent-config.instructions.md`).
5. **File them** as described under "Issues". If nothing survives, say so in one line and stop.
6. **Report** in two or three lines which issues you created or commented on.

## Categories

- **Skills and rules**: a skill or instruction in `.agents/` is missing, wrong, too vague, or contradicts the repo. Fix the source file in `.agents/`; `.claude/` only links to it.
- **Automated checks**: a mechanical mistake (fixed pattern, banned API, file location, format) gets a deterministic check: analyzer rule, test, architecture test or CI step. Read the existing checks first (`scripts/verify.ps1`, `.github/workflows/`, `analysis_options.yaml`); an existing but unwired check is the finding. Prefer a check over a written rule.
- **Review rules**: a judgement call the reviewer should enforce goes into `.agents/instructions/code-review.instructions.md`, not into implementation rules. The reviewer has the least context pressure.
- **Navigation**: the agent took long to find something. Add a pointer in the file the agent reads first (a rule or a skill), not a new document.
- **Pitfalls**: a pitfall that cost time and will recur is fixed where it is loaded on demand: in the skill that runs the step, in an instruction under `.agents/instructions/` whose `paths:` match the files involved, or in a script or check. There is no global lessons file; never propose one. If no such place fits, the issue says so and proposes the narrowest new rule with `paths:`.
- **Steering hygiene**: `CLAUDE.md` and always-loaded rules stay short and hold pointers. Flag instructions that changed nothing, duplicate another file, or belong in a skill loaded on demand.
- **Tool economy**: a call that returned far more than needed, or a sequence that one command or script could replace.
- **Information access**: a missing log, status or read-only view that would have answered the question directly.

## Issues

Use the declared create-issue skill for these writes; the commands below describe the underlying operations, not a second filing pass.

- Search first through the declared search-issue skill. If an open issue covers the same cause, add new evidence through create-issue instead of creating a duplicate.
- Create: `gh issue create --label agent-retro --title "<Bereich>: <Problem>" --body-file <file>`. Write title and body in German.
- Body, short:
  - **Beobachtung**: what happened in this domain step, with its issue/PR URL or completion ID when no PR exists.
  - **Ursache**: the file or missing piece that caused it.
  - **Vorschlag**: the concrete change and the file it goes in, checked as in step 4. Name the merged commit or the code location the values come from.
  - **Akzeptanzkriterien**: one to three observable checks that show the Vorschlag is applied.
  - **Ziel-Capability**: the OpenSpec capability of the later change, assigned per `.agents/instructions/code-review.instructions.md`, section "OpenSpec".
  - **Kategorie**: one of the categories above.
  - **Abhängigkeit** (optional): the open PR and its issue the Vorschlag depends on, as in step 4.
- The repository is public. Never include secrets, tokens, personal or fitness data, user prompts verbatim, or anything about other private projects.
- Do not fix findings inside the pull request you just opened. Each fix is its own pull request with a plain `Issue: #<n>` reference and a verified manual closing Development link through create-pull-request; do not preempt it with a closing body keyword. This is a later workflow recommendation, not a call from retro.

## Writing for agents

Write fixes the way agents read them: short declarative sentences, one rule per line, the reason in a few words, a concrete command or path instead of a description. Put a rule where it is read at the right moment: always-loaded files only for pointers, skills for knowledge needed on demand, review rules for judgement calls, checks for everything mechanical.
