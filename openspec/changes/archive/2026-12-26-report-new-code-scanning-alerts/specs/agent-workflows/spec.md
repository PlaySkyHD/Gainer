## ADDED Requirements

### Requirement: Neue Code-Scanning-Alerts im PR-Bericht

Scheitert ein Check der App `github-advanced-security`, SHALL `scripts/pr_wait.py` an die Meldung `failed check` die neuen Alerts je Schweregrad aus dem Abschnitt „New alerts in code changed by this pull request“ von `output.summary` anhängen, etwa `CodeQL (1 configuration not found; new alerts: 1 high)`. Übernommen werden nur Anzahl und Schweregrad. Fehlt der Abschnitt oder eine solche Zeile, SHALL die Meldung unverändert bleiben.

#### Scenario: Neuer Alert, während eine Analyse fehlt
- **GIVEN** der Check „CodeQL“ ist gescheitert, sein Titel lautet „1 configuration not found“, und `output.summary` nennt unter „New alerts in code changed by this pull request“ die Zeile „1 high“
- **WHEN** `python3 scripts/pr_wait.py <pr> --once` läuft
- **THEN** enthält der Bericht `failed check: CodeQL (1 configuration not found; new alerts: 1 high)` unter `action`

#### Scenario: Nur eine Konfiguration fehlt
- **GIVEN** derselbe gescheiterte Check ohne den Abschnitt zu neuen Alerts
- **WHEN** `pr_wait.py` den Stand bewertet
- **THEN** lautet die Meldung unverändert `failed check: CodeQL (1 configuration not found)`
