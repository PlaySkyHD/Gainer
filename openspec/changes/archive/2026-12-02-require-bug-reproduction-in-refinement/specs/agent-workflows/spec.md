## ADDED Requirements

### Requirement: Nachstellung von Bug-Issues im Refinement
Refinement SHALL für Bug-Issues eine Nachstellung mit dem `origin/main`-SHA festhalten, bevorzugt als roten Test oder Testskizze, sonst als Codebeleg mit Datei, Zeile und Auslöser, und alle Leser und Schreiber der betroffenen Daten aufzählen. Ein Bug ohne Nachstellungsbeleg SHALL nicht `ready` sein. Der Delivery-Preflight SHALL nicht selbst nachstellen, sondern `blocked-needs-refinement` liefern.

#### Scenario: Bug aus einem Review-Befund ohne Nachstellung
- **GIVEN** ein Bug-Issue aus einem Review-Befund nennt eine Ursache, aber keine Nachstellung und keinen SHA
- **WHEN** der Delivery-Preflight die Bereitschaft prüft
- **THEN** liefert er `blocked-needs-refinement` mit der fehlenden Nachstellung als Lücke, ohne selbst nachzustellen

#### Scenario: Fehler lässt sich nicht nachstellen
- **GIVEN** schreibendes Refinement versucht einen gemeldeten Bug auf aktuellem `origin/main` nachzustellen
- **WHEN** der Fehler nicht auftritt
- **THEN** hält es das Ergebnis mit SHA fest und schlägt `already-done` vor
