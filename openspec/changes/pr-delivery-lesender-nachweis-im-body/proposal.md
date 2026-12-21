# Proposal

## Why

Beim Release v0.7.0 war für #794 ein offener Nachweis nach Merge fällig, den laut Markierungskommentar der Agent lesend ausführen kann (`gh run view <release-run> --log`). Der Skill `release` durfte ihn nicht ausführen: Schritt 8 führt Lesebefehle nur aus, wenn der Issue-Body denselben Befehl nennt, `pr-delivery` Schritt 9 schreibt den Befehl aber nur in einen Kommentar. Ein erst nach dem Merge als offen markierter Nachweis ist deshalb nie „Agent lesend“ ausführbar (Issue #1136).

## What Changes

- `pr-delivery` Schritt 9: Kann der Agent einen offenen Nachweis ganz oder teilweise lesend ausführen, übernimmt er den Lesebefehl zusätzlich wörtlich in den Abschnitt „Nachweis nach Merge“ des Issue-Bodys (sonst neu anlegen), mit `<run-id>` als Platzhalter für die Run-ID, nur Befehle aus der festen Liste von `release` Schritt 8, und liest den Body zurück.
- `release` bleibt unverändert; die Vertrauensgrenze (Body statt Kommentartext, feste Befehlsliste) ist gewollt.

Non-Goals: keine Änderung an `release/SKILL.md` oder `collect_release_changes.py`, kein nachträgliches Ändern bereits offener Nachweise wie #794. Keine Security-Auswirkungen über die bestehende Grenze hinaus, keine Breaking Changes, keine Produktjourney.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung „Lesender offener Nachweis im Issue-Body“.

## Impact

`.agents/skills/pr-delivery/SKILL.md`, `openspec/specs/agent-workflows/spec.md`.
