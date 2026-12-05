## ADDED Requirements

### Requirement: Gesundheits-Einwilligung im Runbook

`deploy/RUNBOOK.md` MUST nennen, dass Konten mit „Löschung angefordert“ zeitnah über den Ablauf „Löschanfragen“ gelöscht werden, dass das Prüfkonto die Gesundheits-Einwilligung erteilt und die KI-Zustimmung aus bleibt, dass ältere App-Versionen nach dem Deploy `403 health_consent_required` erhalten, bis sie aktualisiert sind, und die Review Notes (DE/EN) die Löschung unter „Mehr → Datenschutz → Konto löschen“ nennen.

#### Scenario: Angeforderte Löschung
- **GIVEN** die Kontoverwaltung zeigt ein Konto mit „Löschung angefordert“
- **WHEN** der Betreiber dem Runbook folgt
- **THEN** löscht er das Konto über „Endgültig löschen …“ und führt es in der Löschliste

#### Scenario: Prüfkonto
- **WHEN** der Betreiber das Prüfkonto für die Beta App Review vorbereitet
- **THEN** erteilt er darin die Gesundheits-Einwilligung und lässt die KI-Zustimmung aus

#### Scenario: Review Notes nennen die Löschung
- **WHEN** der Betreiber die Review Notes aus dem Runbook kopiert
- **THEN** nennen sie auf Deutsch und Englisch die Löschanfrage unter „Mehr → Datenschutz → Konto löschen“, und jede Fassung bleibt unter 4000 Byte
