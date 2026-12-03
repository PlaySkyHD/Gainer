## ADDED Requirements

### Requirement: Review-Fallback bei parent_not_active
Lehnt `delegate_task` einen code-review-Auftrag mit `parent_not_active` ab, weil der Aufrufer keinen aktiven Thread-Lauf besitzt, SHALL der Workflow einen nativen Claude-Subagent mit demselben Brief als unabhängigen Reviewer starten und die abweichende Methode samt Subagent-ID ausweisen. Jede weitere Runde SHALL dann ein neuer nativer Subagent mit Originalbrief sein. Die Katalogangabe `canRunChildTask` SHALL nicht als Verfügbarkeitsbeleg gelten.

#### Scenario: delegate_task aus nativem Subagent
- **GIVEN** ein Delivery-Lauf läuft als nativer Claude-Subagent eines T3-Threads und `orchestrator_capabilities` meldet `canRunChildTask: true`
- **WHEN** code-review den Review-Task über `delegate_task` anlegt und die Antwort `parent_not_active` lautet
- **THEN** startet der Workflow einen nativen Claude-Subagent mit demselben Brief, weist Methode und Subagent-ID aus und gibt kein Eigenreview als unabhängige Prüfung aus

#### Scenario: Folgerunde im Fallback
- **GIVEN** die erste Review-Runde lief über den nativen Subagent-Fallback
- **WHEN** nach Überarbeitung eine weitere Runde startet
- **THEN** startet ein neuer nativer Subagent mit Originalbrief, bisherigen Befunden, Antworten und offenen Einwänden; der vorherige Subagent wird nicht fortgesetzt
