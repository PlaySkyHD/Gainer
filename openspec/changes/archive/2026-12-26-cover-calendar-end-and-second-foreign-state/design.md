# Design

## Context

Beide Regeln ergänzen vorhandene Punkte: den differenziellen Vergleich von App und Server und die vier Stellen, die wartende Einträge zusammenfassen oder ersetzen.

## Goals / Non-Goals

**Goals:** Umsetzung und Refinement prüfen beide Fälle vor dem ersten Review.

**Non-Goals:** Code ändern, bestehende Regeln umformulieren.

## Decisions

- **Ort:** direkt nach dem Punkt, den die Regel ergänzt, in der Instruction, die für die betroffenen Dateien geladen wird. Verworfen: eine Review-Regel; der Fehler soll vor dem Review auffallen.
- **Ein Change für beide Regeln:** gleiche Capability, je ein Punkt.
- UI, lokale Persistenz, Sync, API, Analytics, RAG und AI-Integration bleiben unverändert; keine neuen Dependencies.

## Risks / Trade-offs

- [Mehr Text in den Instructions] → je ein Punkt mit Vorbild im Code.
