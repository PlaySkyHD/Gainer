## ADDED Requirements

### Requirement: Refinement schließt belegtes already-done
Ergibt ein schreibendes Refinement belegt `already-done`, SHALL es den Beleg mit `origin/main`-SHA als Kommentar veröffentlichen und das Issue im selben Lauf schließen: als `completed`, wenn ein benannter Commit oder PR es erledigt hat, sonst als `not planned`. Danach SHALL es Zustand und nativen Status zurücklesen und den nativen Parent über complete-parent-issue prüfen. Ohne Schreibauftrag SHALL es das Schließen als nächsten Schritt an den Aufrufer zurückgeben.

#### Scenario: Commit hat das Issue erledigt
- **GIVEN** ein schreibendes Refinement belegt, dass ein benannter, auf `origin/main` gemergter PR das Issue erledigt hat
- **WHEN** es sein Ergebnis `already-done` veröffentlicht
- **THEN** kommentiert es den Beleg mit SHA, schließt das Issue als `completed`, liest Zustand und Status Done zurück und prüft den nativen Parent über complete-parent-issue

#### Scenario: Fehler nicht nachstellbar
- **GIVEN** ein schreibendes Refinement kann den gemeldeten Fehler auf aktuellem `origin/main` nicht nachstellen und findet keinen erledigenden Commit
- **WHEN** es sein Ergebnis `already-done` veröffentlicht
- **THEN** schließt es das Issue als `not planned`, und das Issue bleibt nicht offen im Status Backlog

#### Scenario: Ohne Schreibauftrag
- **GIVEN** eine ausdrücklich read-only beauftragte Refinement-Prüfung ergibt belegt `already-done`
- **WHEN** sie ihr Ergebnis liefert
- **THEN** schließt sie das Issue nicht und gibt das Schließen mit Beleg als nächsten Schritt an den Aufrufer zurück
