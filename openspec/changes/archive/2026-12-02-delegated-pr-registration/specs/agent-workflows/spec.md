## ADDED Requirements

### Requirement: T3-Registrierung delegierter Delivery-Läufe
Ein delegierter Delivery-Lauf ohne eigenen T3-Thread SHALL die PR-URL sofort nach dem Anlegen an seinen Orchestrator melden und ohne `watch_pull_request` über `scripts/pr_wait.py` in unterstützter Hintergrundausführung warten. Der Orchestrator SHALL den PR mit `link_pull_request` registrieren. Ein fehlgeschlagener T3-Aufruf im delegierten Lauf SHALL als Umweg berichtet werden, nicht als Blocker.

#### Scenario: Subagent legt einen PR an
- **GIVEN** deliver-issue läuft als delegierter Subagent eines Batches
- **WHEN** der Lauf einen PR erstellt
- **THEN** gibt er die PR-URL an den Orchestrator zurück, und der Orchestrator verknüpft den PR bei T3.

#### Scenario: Verknüpfung scheitert im Orchestrator
- **GIVEN** `link_pull_request` meldet im Orchestrator, dass kein aktiver Thread-Lauf besteht
- **WHEN** die nächste Turn-Grenze erreicht ist
- **THEN** wiederholt der Orchestrator den Aufruf einmal und berichtet einen erneuten Fehler ausdrücklich.
