# Proposal

## Why

Seit #632 / PR #639 steht die öffentliche Datenschutzerklärung in `deploy/Caddyfile` (`handle /datenschutz`), #633 / PR #641 ergänzte die Privacy Manifeste. Erst ein später Review von #632 fand die Weitergabe von Antworten auf Rückfragen beim Muskelvorschlag an OpenAI. Weder der Readiness-Vertrag noch die Review-Regeln verlangen bisher, diese Artefakte bei geänderter Datenverarbeitung zu prüfen (Issue #642).

## What Changes

- `.agents/skills/refinement-readiness.md`, „Designphase im Refinement“: ein Punkt direkt nach „Gewählte Lösung …“ mit Auslösern (Datenkategorien, Zwecke, externe Empfänger/Weitergaben einschließlich MCP, Speicherung, Speicherdauer; je Target Required-Reason-APIs und Tracking), den drei Bestandspfaden und dem Schema „anpassen oder Nichtbetroffenheit begründen“ je Artefakt.
- `.agents/instructions/code-review.instructions.md`, „Was ein Befund ist“: kurzer Befund mit Verweis auf diesen Abschnitt; kosmetische Manifest-Diffs sind kein Befund.
- Non-Goals: keine Rechtsprüfung, keine Änderung an Erklärung, Manifesten, Einwilligung oder Datenflüssen; keine zweite Regel in Delivery-Skills.

## Capabilities

### New Capabilities

### Modified Capabilities
- `agent-workflows`: neue Anforderung zur Prüfung von Datenschutzerklärung und Privacy Manifesten bei geänderter Datenverarbeitung.

## Impact

Nur Regeltexte und die Hauptspec `agent-workflows`. Keine Produktkomponenten, APIs oder Datenmodelle.
