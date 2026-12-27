# Design

## Context

Siehe proposal.md. Beide Seiten teilen heute durch `Tage / 7`. Ist die Tageszahl nicht durch 7 teilbar, ist dieser Quotient nicht endlich und auf dem Server schon auf 28 Stellen gekürzt. Die App rechnet gleich, gleicht es aber mit ihrer Rundung über 8 Stellen aus.

## Goals / Non-Goals

- Ziel: ein Rechenweg für beide Seiten ohne gekürzten Zwischenwert.
- Kein Ziel: andere Rundungsstellen oder Rundungshilfen.

## Decisions

- **Summe × 7 / Tage auf beiden Seiten:** Erst multiplizieren, dann teilen, wie in `backend.instructions.md` verlangt. Verworfen: nur den Server ändern; dann stünden zwei Formeln für dieselbe Kennzahl im Code.
- **Algorithmusversion bleibt `training-analysis-v4`:** Status, Ermüdung und Empfehlung nutzen die beiden Werte nicht; es ändert sich nur die letzte gerundete Stelle.
- **Analytics:** Nur die Berechnung ändert sich. UI, lokale Persistenz, Sync, API und AI-Integration bleiben gleich.

## Risks / Trade-offs

- [Eine Seite weicht bei anderen Summen weiter ab] → einmaliger differenzieller Vergleich beider Seiten mit festem Seed, mit Summen genau auf der Grenze und ihren Nachbarn.
