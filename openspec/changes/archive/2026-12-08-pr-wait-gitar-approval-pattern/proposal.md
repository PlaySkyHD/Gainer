# Proposal

## Why

Direkt nach #780 schrieb `gitar-bot[bot]` bei PR #781 wieder ein Top-Level-Review „✅ Approved“ mit „🟡 Medium risk“ ohne Befunde (issuecomment-7518482488). Der Text endete mit „…, and no issues were found.“. `scripts/pr_wait.py --once` meldete `action needed`, weil `review_reason` eine Freigabe ohne Befundzähler nur an den exakten Satzenden in `CLEAN_REVIEW` erkennt. Gitars Hochvolumen-Modell formuliert die Schlussformel frei; bei #770, #780 und #782 kam je eine neue Variante. Eine Liste exakter Satzenden konvergiert nicht (#782).

## What Changes

- `CLEAN_REVIEW` in `scripts/pr_wait.py` wird eine kompilierte, case-insensitive Regex für die Schlussformel, geprüft per `search` gegen `section.text.strip()`: `(?:^|(?:\.\s+|\n[ \t]*\n)(?=(?-i:N))|, and )(?:no (?:open )?(?:issues|findings) (?:were )?found|no open findings; approved)\.$`. Gegenüber dem Refinement trennen `\.\s+` statt `\. ` und zusätzlich eine Leerzeile (`\n[ \t]*\n`) die Formel vom vorigen Text. So bleibt eine Schlussformel als eigener Absatz wie bisher bei `endswith` erkannt, auch nach einer Zeile ohne Punkt (Gitar-Hinweis in PR #783). Als eigener Satz oder Absatz muss die Formel wie bei `endswith` mit großem „N“ beginnen; nur der `, and`-Nebensatz beginnt klein. So bleiben „…, but\n\nno issues were found.“, „…, but...\n\nno issues found.“ und „…, but e.g. no issues were found.“ Handlung (Codex-Review in PR #783). Ein bloßer Zeilenumbruch mitten im Satz zählt nicht. Sie deckt die vier bekannten Schlüsse ab und lehnt eingeschränkte Formeln („…, but no issues were found.“, „…, and no issues were found, but …“) ab.
- Die übrigen Bedingungen in `review_reason` bleiben unverändert: Badge „✅ Approved“, nur Risiko-Badges oder genau ein Zähler, keine Unterabschnitte.
- Neue Fixture `tests/skills/fixtures/gitar/approved_and_no_issues_pr781.md` und Tests in `GitarCommentTests`: Positivfall pr781 und zwei Negativfälle.

Non-Goals: allgemeine Sprachanalyse, andere Bots, Änderungen an Badges, Zählern, `GITAR_NOTICES`, Verification oder Options. Keine Breaking Changes. Security: unverändert nur lesende GitHub-Aufrufe; die Fixture enthält nur öffentlichen Gitar-Text, keine Secrets oder Fitnessdaten. Zuordnung: Agent-Tooling, keine Produktjourney; keine APIs, Datenmodelle oder Backend-Komponenten betroffen.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Gitar-Freigabe an einer Muster-Schlussformel erkennen“. Die Anforderung aus #780 bleibt gültig, weil das Muster ihren Fall mit abdeckt.

## Impact

- `scripts/pr_wait.py`
- `tests/skills/test_pr_wait.py`, `tests/skills/fixtures/gitar/approved_and_no_issues_pr781.md`
- `openspec/specs/agent-workflows/spec.md` (beim Archivieren)
