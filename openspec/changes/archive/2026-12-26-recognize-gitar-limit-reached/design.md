# Design

## Context

Siehe proposal.md. `gitar_reason` und `is_gitar_boilerplate` lesen `NO_REVIEW_NOTICES` bereits und bleiben unverändert. Das Refinement hat 368 Gitar-Kommentare seit dem 25.11.2026 ausgewertet: Der Eintrag ändert genau die sieben mit diesem Hinweis.

## Goals / Non-Goals

- Ziel: den beobachteten Hinweis erkennen, ohne abweichenden Text durchzulassen.
- Kein Ziel: künftige Wortlaute erraten.

## Decisions

- **Eigener Eintrag mit eigenem Grund:** Der Bericht unterscheidet so nahes und erreichtes Limit.
- **Fester Wortlaut bis auf das Datum (`[A-Z][a-z]+ \d{1,2}`):** wie beim bestehenden Monatslimit-Eintrag.
- **Verworfen, ein gemeinsames Muster für beide Limit-Hinweise:** Die Sätze teilen kaum Text.

## Risks / Trade-offs

- [Gitar ändert den Wortlaut] → Der Kommentar bleibt dann `action needed`; ein unnötiges Lesen ist harmloser als ein falsches `ready`.
