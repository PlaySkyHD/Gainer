## Why

Delivery verlangt bereits vollständiges Refinement, aber eine ausdrücklich abgeschlossene Designphase und eine dauerhaft verfügbare Agent-Übergabe sind bisher nicht eindeutig definiert. Der Batch-Vertrag suggeriert zudem, Hybrid dürfe fehlendes initiales Refinement innerhalb von Delivery nachholen.

## What Changes

Ein gemeinsamer Refinement-Vertrag definiert Design und Bereitschaft. Refinement veröffentlicht Lösung, Entscheidungen und Umsetzungs-/Prüfplan im Issue. Delivery und direkte Implementierung verlangen diese Belege; Labels oder Todo allein genügen nicht. Fehlende Planung geht zurück ins Refinement, in beiden Modi.

Non-Goals: Produktänderungen, neue APIs/Datenmodelle/Backend-Komponenten, automatische neue Sessions, Laufzeit-Erzwingung durch GitHub. Keine neuen Dependencies oder Breaking Changes. Security: bestehende Zuständigkeits- und Berechtigungsregeln bleiben erhalten. Betrifft ausschließlich Entwicklungsworkflows.

## Capabilities

### Modified Capabilities
- agent-workflows: Designphase und belegte Refinement-Bereitschaft vor Delivery.
