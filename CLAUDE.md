## Agent workflow

Issue-Delivery und Skill-Schichten: [.agents/skills/architecture.md](.agents/skills/architecture.md). Einstieg: `deliver-issue <nummer|url>` oder `deliver-issues <auswahl>`; Auswahl bei Implementierung mit PR: [Workflow-Auswahl](.agents/skills/architecture.md#workflow-auswahl). Nach fachlichen Skills führt der zuständige Aufrufer die Retro aus; eigenständige Aufträge unter L5 über `run-with-retro` abschließen (Vertrag: [.agents/skills/domain-completion.md](.agents/skills/domain-completion.md)).

## graphify

This project has a knowledge graph at graphify-out/ with god nodes, community structure, and cross-file relationships.

Rules:
- graphify-out/ is gitignored, so a fresh worktree has no graph. If graphify-out/graph.json is missing, run `graphify update .` first (AST-only, no API cost, about 35 seconds), and put this step in every subagent prompt that explores code.
- If the session start reports that graphify is still building in the background, run `python3 .agents/hooks/graphify_session_start.py --wait` before the first graph navigation instead of `graphify update .`, and put the same step in every subagent prompt that explores code. Until it returns, read sources directly.
- When graphify-out/graph.json exists, run `graphify query "<question>"` before your first grep, search or source-file read for a codebase question, and put this rule in every subagent prompt that explores code. Read raw files only for lines the graph or an earlier read already located. Use `graphify path "<A>" "<B>"` for relationships and `graphify explain "<concept>"` for focused concepts. These return a scoped subgraph, usually much smaller than GRAPH_REPORT.md or raw grep output.
- The graph is code-only (AST) and has no Markdown nodes. For questions answered only by Markdown (skills and rules under `.agents/`, specs under `openspec/`, READMEs and runbooks), skip `graphify query` and use `git grep -n '<term>' origin/main -- <path>` directly. Mixed questions that also touch code still start with `graphify query`.
- If graphify-out/wiki/index.md exists, use it for broad navigation instead of raw source browsing.
- Read graphify-out/GRAPH_REPORT.md only for broad architecture review or when query/path/explain do not surface enough context.
- After modifying code, run `graphify update .` to keep the graph current (AST-only, no API cost).
- SessionStart does not rerun after a fast-forward inside a running session: reload the affected skills and run `graphify update .` before graph navigation (procedure: [.agents/skills/batch-delivery.md](.agents/skills/batch-delivery.md), "Skillbasis vor dem Preflight").
- A committed graphify-out/graph.json is rewritten whole on every build, so a large diff to it in a pull request is expected. Do not flag it as churn or suggest skipping the graph rebuild or its hooks.
