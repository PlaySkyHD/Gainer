# Proposal

## Why

Ein reiner Main-Merge in einen vollständig geprüften PR-Head erzwingt heute eine volle Review-Runde über alle PR-Dateien, obwohl der PR-Diff unverändert bleibt (#877; Belege PR #875, #879, #880, #892, #908, #911, #972, #982, #984, #988). Ursache: `review_brief.py` verlangt, jede Datei am Head zu lesen, und code-review, pr-delivery, merge-gate und batch-delivery erlauben keine Übernahme der Abdeckung über einen Main-Merge. Reviewer wichen deshalb teils vom Brief ab (#908) oder prüften byte-gleiche Diffs erneut (etwa 4 bis 11 % des Sitzungsgewichts je Runde).

## What Changes

- `review_brief.py --merge-of <vor-head>` (verlangt `--prior`, sonst Exit 1): prüft mechanisch, ob der Head ein Merge von main auf den Vor-Head mit gleicher PR-Dateiliste ist, und berechnet einen Delta-Scope aus Remerge-Diff (a), auch von main geänderten PR-Dateien (b) und Dateien mit anderer PR-Änderung (c). Ergebnis: Abschnitt „Merge-Nachprüfung“ statt Review-Scope (Delta leer oder nur Delta-Dateien), sonst volle Runde mit „Merge-Nachprüfung nicht möglich: <Grund>“. Pflichtpfade bleiben vollständig, mit Vermerk „von main geändert“ oder „Abdeckung aus Vor-Head übernommen“; angepasstes Berichtsformat.
- `code-review/SKILL.md` (Schritt 4 und Abdeckungsregel), `pr-delivery/SKILL.md` Schritt 5, `pr-delivery/references/merge-gate.md` und `batch-delivery.md` nennen die Merge-Nachprüfung.
- Tests in `tests/skills/test_review_brief.py` für alle Fälle aus #877, Umsetzung 7.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Merge-Nachprüfung nach Main-Merge“; geändert „Regelabdeckung des unabhängigen Reviews“ und „Review-Brief per Skript“.

## Impact

- Betroffen: `.agents/skills/code-review/scripts/review_brief.py`, `.agents/skills/code-review/SKILL.md`, `.agents/skills/pr-delivery/SKILL.md`, `.agents/skills/pr-delivery/references/merge-gate.md`, `.agents/skills/batch-delivery.md`, `tests/skills/test_review_brief.py`. Keine Produktfunktion, keine APIs oder Datenmodelle (Agent-Umgebung, keine Kernjourney).
- Security: `<vor-head>` wird wie `--head` über stdin aufgelöst; git erhält nur geprüfte SHAs und Pfade aus git-Ausgaben, Pfade über `--literal-pathspecs` (Sonar S8705).
- Breaking Changes: keine. Ohne `--merge-of` bleibt der Brief unverändert.
- Non-Goals: CI-/Sonar-Belege (laufen weiter am neuen Head), Rundenbegrenzung bei Hinweisen (#950), Leseumfang großer Hauptspecs (#873), Kostenzahl je Runde (#868), Verzicht auf den Main-Merge selbst, Merges anderer Branches als main.
