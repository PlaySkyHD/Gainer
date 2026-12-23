# Proposal

## Why

`python3 scripts/pr_wait.py <pr> --once` meldet sonst grüne PRs als `action needed` oder `pending`, obwohl Gitar nichts geprüft hat und nichts zu tun ist (#1158). Belegt sind drei Fälle: nur der Free-Plan-Hinweis (#1145, #1146, #1148, #1157, #1161, #1164), der Monatslimit-Hinweis mit neutraler Verification (#1155, #1160) und ein Lade-Spinner aus der Zeit vor dem aktuellen Head bei älterem `--since` (#1155). Jede Delivery braucht dann einen zusätzlichen Leselauf mit `--since`.

## What Changes

- `scripts/pr_wait.py` kennt den Free-Plan- und den Monatslimit-Hinweis als ganze Zeile. Variabel sind nur die Link-Parameter beziehungsweise das Datum. Steht sonst nur bekannter, harmloser Text im Kommentar und gibt es weder CI-Analyse noch Review, nennt der Hinweis den Grund für die Info-Zeile: `free plan notice, no review` oder `monthly review limit notice, no review`.
- Bekannt werden auch die Fußzeile `[Gitar](https://gitar.ai)`, der Verification-Teil „Auto-approval“ und dessen Set-up-Zeile.
- Die Commit-Zeit des Heads wird immer gelesen. Ein Top-Level-Kommentar von `gitar-bot[bot]` mit Lade-Spinner, dessen letzte Bearbeitung nicht nach dieser Zeit liegt, ist Info statt ausstehend. Steht der Spinner über einem offenen Befund oder einem unbekannten Abschnitt (Gitar lässt das alte Review darunter stehen, belegt in #1096), bleibt der Kommentar Handlung.
- Docstring von `pr_wait.py` sowie die Skills watch-pull-request und babysit-pr nennen beides.

Non-Goals: ein Spinner, der nach dem aktuellen Head geschrieben wurde und nie endet (dafür bleibt `--timeout`); andere Bots; eine allgemeine Erkennung von `> [!…]`-Blöcken. Der Hinweis zählt nicht als Review. Keine Breaking Changes. Security: Es bleiben nur lesende GitHub-Aufrufe; die Vertrauensgrenze bleibt bei Top-Level-Kommentaren von `gitar-bot[bot]`, deren Text Daten sind. Die Fixtures enthalten nur Gitar-Text. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gitar-Nutzungshinweise ohne Review sind Info“; „PR-Watch wertet bearbeitete Kommentare“ bekommt die Ausnahme für den veralteten Spinner. „Gitar-Nutzungshinweise sind kein Handlungsbedarf“ bleibt unverändert.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`, `tests/skills/fixtures/gitar/notice_free_plan_pr1157.md`, `tests/skills/fixtures/gitar/notice_monthly_limit_pr1155.md`
- `.agents/skills/watch-pull-request/SKILL.md`, `.agents/skills/babysit-pr/SKILL.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
