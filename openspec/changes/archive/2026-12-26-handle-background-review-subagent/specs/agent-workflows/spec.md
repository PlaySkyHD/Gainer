## ADDED Requirements

### Requirement: Review-Subagent startet trotz Vordergrund-Vorgabe im Hintergrund
Startet das Werkzeug den nativen Review-Subagent trotz Vordergrund-Vorgabe im Hintergrund, SHALL der Aufrufer auf dessen Abschlussmeldung warten, ohne zweiten Claude-Reviewer und ohne Abfragen der Ausgabedatei. Ein Lauf mit eigenem Thread SHALL dafür seinen Turn beenden. Ein Lauf ohne eigenen Thread SHALL seinen Turn mit kurzen begrenzten Wartebefehlen offen halten und den Subagent nach 30 Minuten ohne Bericht beenden und `blocked-review` melden.

#### Scenario: Lauf mit eigenem Thread
- **GIVEN** eine Delivery-Session mit eigenem Thread startet den Review-Subagent mit Vordergrund-Vorgabe, und das Werkzeug meldet einen Hintergrundstart
- **WHEN** sie auf den Bericht wartet
- **THEN** beendet sie ihren Turn und setzt nach der Abschlussmeldung mit der Triage fort

#### Scenario: Lauf ohne eigenen Thread
- **GIVEN** ein delegierter Lauf ist selbst ein Subagent, und sein Review-Subagent startet im Hintergrund
- **WHEN** er auf den Bericht wartet
- **THEN** beendet er seinen Turn nicht, weil die Abschlussmeldung sonst an die Hauptsitzung gehen kann

## MODIFIED Requirements

### Requirement: Brief verbietet Turn-Ende nach Teilskill
Jeder Brief an eine Batch-Session oder einen delegierten Delivery-Lauf SHALL die Batch-Lauf-ID nennen und ein Turn-Ende nach einem Teilskill verbieten. Erlaubt ist es nur beim Warten auf den PR-Watch, einen laufenden T3-`delegate_task` oder, mit eigenem Thread, einen im Hintergrund gestarteten Review-Subagent und nach dem Abschlussbericht. Nach einem Wake oder Anstoß während eines T3-Tasks SHALL der Lauf ihn per `task_status` prüfen und keinen zweiten Task derselben Runde starten.

#### Scenario: Teilskill abgeschlossen
- **GIVEN** eine Batch-Session hat `openspec-verify-change` abgeschlossen
- **WHEN** sie den nächsten Schritt bestimmt
- **THEN** setzt sie den Lauf fort, statt ihren Turn zu beenden

#### Scenario: Warten auf delegierte Review-Runde
- **GIVEN** eine Batch-Session hat in T3 eine Review-Runde per `delegate_task` gestartet
- **WHEN** sie auf das Ergebnis wartet
- **THEN** beendet sie ihren Turn und setzt nach dem Wake fort, ohne einen zweiten Review-Task derselben Runde zu starten
