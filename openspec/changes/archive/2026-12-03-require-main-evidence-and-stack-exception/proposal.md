## Why

Retro-Issue #554 entstand in PR #552 und beschrieb Code, den es nur in diesem noch offenen PR gab. Weder Retro noch Readiness-Preflight erkannten das: #554 galt als `ready`, erst die Delivery im Worktree auf `origin/main` fand die fehlende Grundlage (#566). Die Regeln kannten für diesen Fall nur Warten; die vom Nutzer erlaubte Stapelausnahme musste ad hoc erfragt werden. Ein nur per `gh pr create --base <feature-branch>` angelegter PR bekam zudem keine Workflows, weil diese auf `main` filtern.

## What Changes

- `retro` Schritt 4: Namen und Pfade gegen `origin/main` prüfen. Stammen sie aus einem offenen PR, im Body einen Abschnitt **Abhängigkeit** mit PR und dessen Issue ergänzen und nach dem Anlegen die native Abhängigkeit `blocked-by` über `link-issue-relations` setzen. `link-issue-relations` kommt in die `direct_skills` von retro; layers.json und `docs/skill-graph.html` werden regeneriert. Die Body-Vorlage nennt **Abhängigkeit** als optionalen Abschnitt.
- `refine-issue`: genannte Typen, Member und Pfade auf `origin/main` nachweisen; fehlen sie wegen eines offenen PRs, `blocked-by-dependency` statt `ready`, im schreibenden Refinement mit nativer Abhängigkeit.
- `deliver-issues`: Ausnahme vom Stapelverbot nur in hybrid mit ausdrücklicher Nutzerfreigabe für den konkreten PR, nur per `gh stack link`, nie per bloßem `--base <feature-branch>`, Merge erst nach dem Basis-PR mit Basis `main`; in agentic keine Ausnahme.
- `create-pull-request`: an der `--base main`-Stelle nur ein Verweis auf diese Ausnahme.

Entscheidungen: Retro setzt die Beziehung selbst (L3 → L1 erlaubt), statt sie jedem Aufrufer zu überlassen oder das Issue erst nach dem Merge anzulegen; die Session endet sonst vorher und der Befund ginge verloren. Die Stapelregel steht nur in deliver-issues.

Non-Goals: Stacking als regulärer Weg, Änderungen an Workflow-Triggern, automatische Installation von `gh stack`, Umbau bestehender Stacks (#565), merge-pull-request.

## Capabilities

### New Capabilities

### Modified Capabilities
- agent-workflows: Nachweis auf `origin/main` in Retro und Readiness, Abhängigkeit zu offenen PRs, Ausnahme für gestapelte PRs.

## Impact

`.agents/skills/retro/SKILL.md`, `.agents/skills/refine-issue/SKILL.md`, `.agents/skills/deliver-issues/SKILL.md`, `.agents/skills/create-pull-request/SKILL.md`, `.agents/skills/layers.json`, `docs/skill-graph.html`.
