# Design

## Context

Build und XCTest laufen auf zwei Runnern, weil ein neu angelegter Simulator den 3-Kern-Runner nach dem ersten Boot mehrere Minuten auslastet (`34078077`). Bisher bootete der XCTest-Job parallel zum Build und fragte dessen Zustand in einer Schleife ab. Messwerte je Schritt stehen in Issue #1207.

Neustarts nur dieses Jobs zeigen den Ablauf mit fertigem Build: 593, 669, 572, 549 und 723 s. Der Warteschritt brauchte dabei 36 bis 68 s für einen einzigen `gh api`-Aufruf, das Laden 44 bis 76 s, das Aufräumen am Ende bis zu 113 s.

## Goals / Non-Goals

**Goals:** Der Job bleibt für Pull Requests im 12-Minuten-Limit; ein gescheiterter Build kostet keine Wartezeit.

**Non-Goals:** Kürzerer Gesamtlauf, andere Runner, Änderungen an der Testauswahl.

## Decisions

- **`needs: ios-build` statt Warteschleife.** GitHub startet den Job nach erfolgreichem Build und überspringt ihn sonst, weil seine Bedingung keine Statusfunktion enthält. Alternative: ein Hilfsjob, der den Start verzögert, bis der Build fast fertig ist. Verworfen, weil er eine Abfrageschleife behält und vom Build-Tempo abhängt.
- **Laden vor dem Boot.** Netz und Entpacken laufen auf dem ruhigen Runner.
- **Simulator am Ende herunterfahren.** Der Runner (v2.338.2, `JobExtension.cs`, `ProcessExtensions.cs`) startet auf macOS für jeden seit Jobbeginn neuen Prozess ein eigenes `ps`. Weniger Prozesse heißt weniger Aufrufe. Der Schritt steht nach dem Diagnose-Upload, hat 2 Minuten Zeit und `continue-on-error`, damit er weder Diagnose noch Ergebnis gefährdet. Er gibt die Prozesszahl vorher und nachher aus.
- **Kein neuer Test.** `testing.instructions.md` schließt Tests auf Workflow-Inhalte aus; `test_ci_budget.py` prüft das Limit, actionlint die Abhängigkeit.

## Risks / Trade-offs

- [Der Gesamtlauf wird etwa 5 Minuten länger] → angenommen; ein Abbruch kostet einen Neustart von rund 10 Minuten.
- [Die Suite startet kürzer nach dem Boot als bisher; ein vorgewärmter Lauf hing früher in einem Test (`3192437b`)] → drei Läufe am PR-Head; bei einem Hänger rückt das Laden wieder hinter den Boot.
- [Das Herunterfahren dauert auf dem ausgelasteten Runner länger, als es spart] → Messung am PR; dann entfällt der Schritt.
