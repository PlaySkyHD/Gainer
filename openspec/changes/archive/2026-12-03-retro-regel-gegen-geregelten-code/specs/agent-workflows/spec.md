## ADDED Requirements

### Requirement: Retro prüft neue Regel gegen den geregelten Bestand
Fügt ein Retro-Vorschlag eine Regel für Code oder Konfiguration hinzu, SHALL `retro` in Schritt 4 die Regel gegen jede bestehende Stelle auf `origin/main` prüfen, die sie regelt, etwa alle Workflows für eine Workflow-Regel. Bricht bestehender Code die Regel, SHALL der Vorschlag die Regel enger fassen oder die Änderung dieser Stelle selbst enthalten.

#### Scenario: Bestehender Workflow bricht die vorgeschlagene Regel
- **GIVEN** ein Retro-Vorschlag will festschreiben, dass Jobs keinen Ref aus einem `workflow_dispatch`-Input auschecken
- **AND** `.github/workflows/deploy.yml` übernimmt `ref` aus `workflow_dispatch` und checkt ihn im Job `build` aus
- **WHEN** retro den Vorschlag in Schritt 4 prüft, etwa mit `git grep -n 'ref:' origin/main -- .github/workflows`
- **THEN** fasst das Issue die Regel enger, sodass der manuelle Deploy zulässig bleibt, oder nimmt die Änderung an `deploy.yml` in denselben Vorschlag auf

#### Scenario: Kein bestehender Verstoß
- **GIVEN** ein Retro-Vorschlag fügt eine Regel für Code oder Konfiguration hinzu
- **WHEN** die Prüfung aller geregelten Stellen keinen Verstoß findet
- **THEN** übernimmt das Issue die Regel unverändert
