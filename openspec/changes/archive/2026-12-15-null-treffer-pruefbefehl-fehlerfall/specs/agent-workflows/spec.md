## ADDED Requirements

### Requirement: Prüfbefehl mit Null-Treffer-Erfolg belegt den Fehlerfall
Schließt ein im Refinement festgelegter Prüfbefehl aus null Treffern oder leerer Ausgabe auf Erfolg, etwa `… | grep -c` = `0`, SHALL das Design auch den Fehlerfall festlegen: Ein gescheiterter oder leerer Abruf SHALL nicht als Erfolg zählen. Bei einer Pipeline SHALL die Eingabe zuerst in eine Datei gehen und Exit 0 sowie eine nicht leere Datei geprüft werden; sonst gilt das Ergebnis als unbekannt.

#### Scenario: Refinement legt einen Log-Abruf mit grep -c fest
- **GIVEN** ein Refinement legt `gh api …/logs | grep -c …` = `0` als Prüfbefehl fest
- **WHEN** es das Design vor `ready` ausarbeitet
- **THEN** holt der Prüfbefehl das Log zuerst in eine Datei und prüft Exit 0 und eine nicht leere Datei, bevor er zählt

#### Scenario: Abruf scheitert oder liefert eine leere Datei
- **GIVEN** der Abruf endet mit Exit ungleich 0 oder die Datei ist leer
- **WHEN** der Prüfbefehl ausgewertet wird
- **THEN** gilt das Ergebnis als unbekannt, nicht als „keine Treffer“
