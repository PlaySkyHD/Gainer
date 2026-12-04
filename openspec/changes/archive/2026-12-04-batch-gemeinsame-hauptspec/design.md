# Design

## Context

Siehe proposal.md – Why. Belegtes Fremdverhalten: OpenSpec 1.14.2 setzt beim Archivieren bestehende Anforderungen in ursprünglicher Reihenfolge zusammen und hängt neue ADDED-Anforderungen danach an (`dist/core/specs-apply.js`). Zwei Archive derselben Capability ändern dadurch dieselbe Stelle am Ende der Hauptspec. Git-Historie von `openspec/specs/agent-workflows/spec.md` auf main zeigt die Archiv-Commits von #612, #594, #598 und zwei Merge-Commits `Merge origin/main into feat/issue-598-goldens-workflow`.

## Goals / Non-Goals

Goals: die Regel an der einen Stelle festhalten, die Parallelisierung von Deliveries regelt, und den zweiten Ort darauf verweisen lassen.

Non-Goals: siehe proposal.md.

## Decisions

- **Regelort:** `batch-delivery.md` ist der gemeinsame Batch-Vertrag für deliver-issues und deliver-retro-issues. `deliver-issues/SKILL.md` Zeile „Parallelisierung nur auf ausdrücklichen Nutzerauftrag, mit disjunkten Dateibereichen …“ beschreibt dieselbe Bedingung und erhält einen Verweis statt einer Kopie. Das Issue nannte diese zweite Stelle nicht; `git grep -n -i parallel origin/main -- .agents` findet sie.
- **Kein Verbot:** Umsetzung darf parallel laufen; nur Merge-Reihenfolge oder eingeplante Neu-Belege sind Pflicht. Ein Verbot würde unabhängige Umsetzungsarbeit unnötig serialisieren.

## Risks / Trade-offs

- Prosa-Regel ohne mechanische Prüfung → die Kollision ist erst beim Merge sichtbar und betrifft nur Batch-Planung; eine Prüfung würde Laufzeitwissen über parallele Läufe brauchen.
