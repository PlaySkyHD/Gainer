# Design

## Context

Siehe proposal.md. Einziger Leser von `CLEAN_REVIEW` ist `review_reason`. Das Refinement hat 368 Gitar-Kommentare seit dem 25.11.2026 ausgewertet: Mit der Änderung wechseln genau 18 von Handlung zu Info, alle ohne Befundzähler und mit einer im Issue #1240 belegten Formel.

## Goals / Non-Goals

- Ziel: beobachtete Freigabeformeln erkennen, ohne eine eingeschränkte Freigabe durchzulassen.
- Kein Ziel: künftige Formeln erraten.

## Decisions

- **Ein Baustein vor und nach dem Kern:** Das setzt den Weg aus #854 fort, kombinierbare Teile statt einer Alternative je Satz.
- **Badge, Zähler und „keine Unterabschnitte“ bleiben Pflicht:** Die Formel allein genügt weiterhin nicht.
- **Verworfen, „✅ Approved“ allein als Freigabe:** Nach `.agents/skills/code-review/SKILL.md` beweist „Approved“ keine Befundfreiheit.
- **Verworfen, beliebiger Teilsatz vor dem Semikolon:** Er ließe auch „Zwei Probleme offen; es wurden keine offenen Probleme gefunden.“ durch. Ein falsches `ready` ist schlimmer als ein unnötiges `action needed`.

## Risks / Trade-offs

- [Der Baustein erlaubt auch nicht beobachtete Kombinationen, etwa eine Freigabe vor und nach dem Kern] → Jede davon ist eine uneingeschränkte Freigabe; Verneinung und Zusätze scheitern am festen Wortlaut und am Textende.
