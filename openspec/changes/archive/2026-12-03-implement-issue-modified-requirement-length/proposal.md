## Why

Bei #544 (PR #562) verlängerte ein Change die bestehende Anforderung „Lokaler Restore-Drill ohne Cloud“ per MODIFIED auf 666 Zeichen. `openspec validate <change> --strict` war grün; erst `openspec validate --specs --strict` nach dem Archivieren meldete „Requirement text is very long (>500 characters)“. Nachgestellt mit der gepinnten CLI 1.14.2 auf `origin/main` 1554863f: Die Change-Validierung meldet die Länge nur bei ADDED-Anforderungen, nicht bei MODIFIED. `implement-issue` Schritt 2 nennt nur die Change-Validierung, daher fällt der Fehler erst nach der Implementierung auf (#563, zuvor schon #121).

## What Changes

- `implement-issue` Schritt 2: nach „Prüfe Scope und `openspec validate <change> --strict`.“ den Hinweis ergänzen „Die Change-Validierung prüft die Länge von MODIFIED-Anforderungen nicht. Den Anforderungstext (ohne Szenarien) unter 500 Zeichen halten; eine neue Pflicht als eigene ADDED-Anforderung anlegen, statt eine bestehende zu verlängern.“
- Die Prüfung nach dem Archivieren (`openspec validate --specs --strict`) bleibt unverändert die verbindliche Kontrolle.

Non-Goals: keine Änderung an `code-review.instructions.md`, an anderen Skills, an den Schichtmetadaten oder an der OpenSpec-CLI.

## Capabilities

### Modified Capabilities
- agent-workflows: implement-issue weist vor der Implementierung auf die Längengrenze von MODIFIED-Anforderungen hin.
