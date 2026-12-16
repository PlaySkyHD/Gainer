## MODIFIED Requirements

### Requirement: Bestand vor der ersten Produktfrage im Refinement
Vor der ersten Produktfrage im Refinement SHALL der Agent den Bestand belegen: vorhandene Funktionen in Code, Specs und MCP-Tools sowie erfasste Daten. Optionen SHALL er nur daraus ableiten. Die Frage SHALL das Feature zuerst in Nutzersprache erklären (was der Nutzer sieht und tut), das vorhandene Verhalten nennen und je Option die Folge für den Nutzer; Code- und Issue-Namen nur ergänzend. Gilt in hybrid und für Fragen eines `blocked-needs-refinement`; Regel in `refinement-readiness.md`.

#### Scenario: Ideen-Issue nimmt eine fehlende Funktion an (hybrid)
- **GIVEN** ein Ideen-Issue nimmt an, eine Funktion fehle, und der Code enthält sie bereits
- **WHEN** der Agent das Issue in hybrid refinet
- **THEN** belegt er den Bestand vor der ersten Frage
- **AND** bietet keine Option an, die das Vorhandene neu baut, und nennt das vorhandene Verhalten in der Frage

#### Scenario: Offene Frage im agentic-Blocker
- **GIVEN** ein agentic-Refinement endet mit `blocked-needs-refinement`
- **WHEN** der Agent die offenen Fragen formuliert
- **THEN** nennt jede Frage das belegte vorhandene Verhalten und stützt sich nicht auf eine ungeprüfte Annahme aus dem Issue

#### Scenario: Frage zu einem Feature, das der Nutzer nicht kennt
- **GIVEN** ein Refinement braucht eine Entscheidung zu einem Feature mit Code-Begriffen wie `Manual` und Issue-Verweisen wie `#931`
- **WHEN** der Agent die erste Produktfrage stellt
- **THEN** beschreibt die Frage zuerst, was der Nutzer in der App sieht und tut, und warum die Lücke ihn betrifft
- **AND** nennt je Option die Folge für den Nutzer und Code- oder Issue-Namen erst danach

## ADDED Requirements

### Requirement: Neue Aufzählungswerte und Spec-Titel im Refinement
Führt ein Issue einen neuen Wert in eine bestehende Aufzählung ein, SHALL das Design neben einem gleichartigen Vorbildwert auch die Werte durchsuchen, deren Verhalten der neue Wert übernimmt; jeder Treffer SHALL mit Entscheidung im Scope stehen oder begründet unverändert bleiben. Bei einem fortlaufenden Zähler SHALL `refinement-readiness.md` auf die Regel in `sync.instructions.md` verweisen, dass betroffene Spec-Anforderungen die Zahl nicht im Titel tragen. Regel in `refinement-readiness.md`.

#### Scenario: Neuer Wert übernimmt das Verhalten bestehender Werte
- **GIVEN** ein Issue führt die Sportart Laufband ein, die das Verhalten von Gehen und Laufen übernimmt, und eine Sonderregel hängt nur an `Walking` und `Running`
- **WHEN** das Refinement das Design ausarbeitet
- **THEN** sucht es nach `Walking` und `Running`, nicht nur nach einem Vorbildwert wie `StairStepper`
- **AND** jeder Treffer steht mit Entscheidung im Scope oder begründet unverändert

### Requirement: VoiceOver-Elemente in Listen der App
`mobile.instructions.md` SHALL im Abschnitt „Oberfläche“ festhalten, dass VoiceOver ein Kind einer `ListView` als ein Element liest. Hinweise, Zähler und Fehlertexte neben einer Taste SHALL die App als eigenes Kind der Liste setzen oder in `Semantics(container: true)` hüllen. Der Widget-Test SHALL das Label mit `find.bySemanticsLabel` prüfen.

#### Scenario: Hinweis und Taste in derselben Column
- **GIVEN** ein Bildschirm zeigt in einer `ListView` einen Längenhinweis und eine Taste in derselben `Column`
- **WHEN** ein Agent den Bildschirm nach `mobile.instructions.md` umsetzt
- **THEN** steht der Hinweis als eigenes Listenkind oder in `Semantics(container: true)`, und VoiceOver liest ihn getrennt von der Taste
- **AND** der Widget-Test findet das Label mit `find.bySemanticsLabel`

### Requirement: Lokaler Format-Check wie die CI
`scripts/verify.ps1` SHALL `dotnet format` mit `--severity info` aufrufen wie der CI-Job „Format, lock files and release artifacts“ in `ci.yml`. `backend.instructions.md` SHALL für geänderte C#-Dateien vor dem Push den Befehl `dotnet format Gainer.slnx --verify-no-changes --severity info --no-restore --include <Dateien>` nennen, weil Build und Pre-commit-Hook Code-Style-Regeln der Stufe `info` nicht melden.

#### Scenario: Code-Style-Befund der Stufe info
- **GIVEN** eine geänderte C#-Datei verletzt IDE0090, die nur mit `--severity info` gemeldet wird
- **WHEN** der Agent vor dem Push den Befehl aus `backend.instructions.md` oder `scripts/verify.ps1` ausführt
- **THEN** meldet die lokale Prüfung den Befund wie der CI-Job, bevor ein Push einen zusätzlichen Head erzeugt
