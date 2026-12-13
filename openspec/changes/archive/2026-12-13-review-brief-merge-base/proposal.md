# Proposal

## Why

`review_brief.py --base origin/main --head HEAD` nimmt bei einem abgezweigten Branch die Spitze von `origin/main` als Basis. Dateiliste, „Basis“ und Diff-Befehl im Brief enthalten dann fremde main-Änderungen, etwa archivierte Changes als „am Head gelöscht“ (PR #920, Review-Runde 8; #958). Die Regel „Basis = Merge-Base“ steht nur als Prosa in pr-delivery und wurde trotzdem verfehlt.

## What Changes

- `review_brief.py` ersetzt die aufgelöste Basis durch die Merge-Base von Basis und Head. Dateiliste, gelöschte Dateien, „Basis“ und der Diff-Befehl im Brief nennen diese SHA. Ist die Basis schon Vorfahr des Heads, bleibt der Brief unverändert. Ohne gemeinsamen Vorfahren endet das Skript mit Exit 1.
- `code-review/SKILL.md` Schritt 4 nennt die Merge-Base als Basis des Skripts.
- Tests in `tests/skills/test_review_brief.py` für abgezweigten Branch, Vorfahr-Basis und fehlenden gemeinsamen Vorfahren.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Merge-Base als Basis des Review-Briefs“.

## Impact

- Betroffen: `.agents/skills/code-review/scripts/review_brief.py`, `.agents/skills/code-review/SKILL.md`, `tests/skills/test_review_brief.py`. Keine APIs, Datenmodelle oder Backend-Komponenten, keine Produktfunktion (Agent-Umgebung, keine Kernjourney).
- Security: Die Merge-Base wird nur aus bereits geprüften SHAs berechnet; kein Wert aus CLI-Argumenten wird git-Argument (Sonar S8705).
- Breaking Changes: keine. Aufrufer, die schon die Merge-Base übergeben, erhalten denselben Brief.
- Non-Goals: Merge-Nachprüfung (#877), Leseumfang (#873), Berichtsformat (#868), Pfadprüfung von `--prior` (#919).
