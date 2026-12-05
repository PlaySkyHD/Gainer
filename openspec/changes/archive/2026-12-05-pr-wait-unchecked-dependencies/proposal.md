# Proposal

## Why

Gitar zeigt im Verification-Abschnitt jetzt nicht geprüfte Dependencies (`Dependencies 0/51 checked`, Paketzeilen mit `Not checked`, `46 more dependencies`). `scripts/pr_wait.py` lehnt diese Struktur vollständig ab: Der echte Kommentar aus PR #692 mit `✅ Approved` / `No issues found.` ergibt bei sonst grünem Snapshot `action needed` (Exit 1). Agents müssen den Kommentar manuell lesen und den `--since`-Cursor weiterschieben (Issue #693).

## What Changes

- `verification_reason()` erkennt einen direkten Unterabschnitt `Dependencies` mit dem Badge `0/<N> checked`, ausschließlich vollständig passenden Paketzeilen ``⬜ `<paket>@<version>` Not checked`` und `<N> more dependencies` als neutral. Ein Elternbadge `Dependencies 0/<N> checked` gilt nur zusammen mit diesem Unterabschnitt und übereinstimmender Gesamtzahl.
- Geprüfte Zähler (`1/N`), widersprüchliche Zähler, andere Paketstatus, Zusatztext, unbekannte Unterabschnitte oder Dependency-Text außerhalb dieses Teils bleiben Handlung.
- Modul-Docstring nennt nicht geprüfte Dependencies als bekannte Verification-Boilerplate.
- Neues Fixture `tests/skills/fixtures/gitar/approved_dependencies_pr692.md` aus dem echten Kommentar und Tests in `GitarCommentTests`.

Non-Goals: keine Dependency-Prüfung, keine Bot-Konfiguration, keine neuen Autorenfreigaben, kein Parser-Umbau, keine Änderung an Cursor, Timeout, Exitcodes oder Berichtsformat. Keine Security-Auswirkung (nur lokale Klassifizierung eines gelesenen Kommentars, kein GitHub-Write); keine Breaking Changes; keine APIs, Datenmodelle oder Backend-Komponenten betroffen. Reines Agent-Werkzeug, keine Produkt-Journey.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: Anforderung „PR-Watch wertet bearbeitete Kommentare“ ergänzt nicht geprüfte Dependencies als neutrale Verification und nennt die Gegenfälle.

## Impact

`scripts/pr_wait.py` (Verification-Klassifizierung, Docstring), `tests/skills/test_pr_wait.py`, neues Fixture, `openspec/specs/agent-workflows/spec.md`. Keine neue Dependency.
