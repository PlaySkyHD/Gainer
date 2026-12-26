# Design

## Context

Die gepinnte CLI 2.3.0 vergleicht `requirementText.length > 500`, also UTF-16-Einheiten: Ein Umlaut zählt 1, ein Emoji wie 🟡 zählt 2.

## Goals / Non-Goals

**Goals:** Die Designphase misst dieselbe Länge, an der die CLI die Grenze prüft.

**Non-Goals:** die Grenze selbst, ein eigenes Skript.

## Decisions

- **Python-Einzeiler über stdin-Bytes:** Er dekodiert selbst als UTF-8 und zählt die Einheiten der UTF-16-Kodierung. Die Locale spielt keine Rolle.
- Verworfen: `LC_ALL=C.UTF-8 wc -m` (die Locale fehlt auf manchen Systemen, Emoji zählen 1), `len()` auf Codepunkten (bei Emoji zu niedrig), nur `openspec validate` (im Refinement gibt es noch keinen Change).

## Risks / Trade-offs

- Leerzeilen zwischen Absätzen zählt die CLI nicht mit, der Befehl schon. Er liegt dann um 1 bis 2 zu hoch; das ist die sichere Richtung.
