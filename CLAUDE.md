## Lessons learned

Issue-Delivery und Skill-Schichten: [.agents/skills/architecture.md](.agents/skills/architecture.md). Einstieg: `deliver-issue <nummer|url>` oder `deliver-issues <auswahl>`. Nach fachlichen Skills führt der zuständige Aufrufer die Retro aus; eigenständige Aufträge unter L5 über `run-with-retro` abschließen (Vertrag: [.agents/skills/domain-completion.md](.agents/skills/domain-completion.md)).

Before working in this repo or briefing subagents, read `docs/agent-lessons-learned.md` (worktrees start on main, Swift only builds in CI, Pigeon/format, golden previews via `apps/mobile/tool/preview_goldens.sh`, deploy steps, design and sync rules). Read it from the remote, not from the local checkout: `git fetch origin`, then `git show origin/main:docs/agent-lessons-learned.md`. A local `main` can lag far behind `origin/main` and hold outdated rules, so never treat it as current (check with `git rev-list --left-right --count main...origin/main`); start new branches from `origin/main` in an own worktree and leave the main checkout untouched. Put these two commands, not just the file path, in every subagent prompt.

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- graphify-out/ is gitignored, so a fresh worktree has no graph. If graphify-out/graph.json is missing, run `graphify update .` first (AST-only, no API cost, about 35 seconds), and put this step in every subagent prompt that explores code.
- When graphify-out/graph.json exists, run `graphify query "<question>"` before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. Read raw files only for lines the graph or an earlier read already located. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
