# Design

## Context

`.agents/instructions/backend.instructions.md` fordert im Abschnitt „MCP-Connector“ eine gemeinsame Fixture unter `contracts/fixtures/`, wenn App und Server dieselbe Kennzahl rechnen. `mobile.instructions.md` verweist auf diesen Abschnitt. `contracts/fixtures/caffeine-curve.json` schreibt inzwischen Rundung auf ganze mg (0,5 aufrunden) vor dem Vergleich mit 400 mg vor und enthält die Fälle „Genau 400 mg ohne Hinweis“, 400,2 → 400/false und 400,5 → 401/true.

## Goals / Non-Goals

**Goals:**
- Fachliche Schwelle (unter/gleich/über) und Rundungsgrenze (beiderseits/genau darauf) als getrennte Pflichtfälle nennen.
- Präzision, Rundungsmodus und Reihenfolge von Rundung und Vergleich als Fixture-Dokumentation verlangen.
- Das Beispiel #709 mit den Werten der bestehenden Fixture nennen.

**Non-Goals:**
- Kein universeller Rundungsmodus; Präzision und Reihenfolge bestimmt der bestehende Fachvertrag jeder Kennzahl.
- Keine unzulässigen Werte als künstliche Pflichtfälle (z. B. negative Koffeindosen).
- Keine Änderung an Fixtures, Tests, Mobile- oder Code-Review-Instructions.

## Decisions

- **Den vorhandenen Fixture-Punkt ersetzen statt einer neuen Regeldatei.** Agenten lesen die Regel dort, wo sie schon steht; Mobile verweist weiterhin auf diesen Abschnitt als einzige Quelle.
- **Schwelle und Rundungsgrenze getrennt.** 400,2/400,5 decken die Rundungsgrenze 400,5 ab, nicht Unter-/Gleich-/Über-Fälle der Schwelle 400. Kontrollrechnung bei positiver Ganzzahlrundung (0,5 aufrunden, Vergleich „gerundete Summe > 400“): 399,9 → 400/false, 400,0 → 400/false, 400,1 → 400/false; 400,49 → 400/false, 400,50 → 401/true, 400,51 → 401/true.
- **Keine Tests, die einen Instruktionssatz spiegeln.** Prüfung per Diff, `git grep` und `python3 scripts/check_skill_layers.py`.

## Risks / Trade-offs

- Längerer Instruction-Punkt → Wortlaut knapp, ein Beispiel.
