## MODIFIED Requirements

### Requirement: Brief verbietet Turn-Ende nach Teilskill
Jeder Brief an eine Batch-Session oder einen delegierten Delivery-Lauf SHALL die Batch-Lauf-ID nennen und festlegen, dass der Lauf seinen Turn nie nach einem Teilskill beendet, sondern erst beim Warten auf den PR-Watch oder auf einen laufenden T3-`delegate_task` oder nach dem Abschlussbericht. Nach einem Wake oder Anstoß während eines solchen Tasks SHALL der Lauf den Task per `task_status` prüfen und keinen zweiten Task derselben Runde starten.

#### Scenario: Teilskill abgeschlossen
- **GIVEN** eine Batch-Session hat `openspec-verify-change` abgeschlossen
- **WHEN** sie den nächsten Schritt bestimmt
- **THEN** setzt sie den Lauf fort, statt ihren Turn zu beenden

#### Scenario: Warten auf delegierte Review-Runde
- **GIVEN** eine Batch-Session hat in T3 eine Review-Runde per `delegate_task` gestartet
- **WHEN** sie auf das Ergebnis wartet
- **THEN** beendet sie ihren Turn und setzt nach dem Wake fort, ohne einen zweiten Review-Task derselben Runde zu starten
