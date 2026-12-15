## ADDED Requirements

### Requirement: Codex-Start trotz Timeout der Katalog-Statusprüfung
code-review SHALL einen Codex-Provider, dessen einzige Katalog-Einschränkung ein Timeout der Statusprüfung ist („Timed out while checking … provider status“), nicht allein wegen `canRunCrossProviderChildTask: false` als nicht verfügbar werten, sondern je Runde genau einen `delegate_task` nach Punkt Start versuchen. Lehnt delegate_task ab oder scheitert der Task, gelten die übrigen Regeln zur Nichtverfügbarkeit. Andere Einschränkungen SHALL keinen Start auslösen.

#### Scenario: Timeout als einzige Einschränkung, Task startet
- **GIVEN** der Katalog meldet für Codex `canRunCrossProviderChildTask: false` mit dem Timeout der Statusprüfung als einziger Einschränkung
- **WHEN** code-review eine Runde startet
- **THEN** startet genau ein Codex-Task nach Punkt Start, und das Codex-Review läuft wie sonst

#### Scenario: Startversuch wird abgelehnt
- **GIVEN** der Katalog meldet nur den Timeout der Statusprüfung
- **WHEN** delegate_task den Startversuch mit `provider_unavailable` ablehnt
- **THEN** folgt in dieser Runde keine weitere Wiederholung, und die Nichtverfügbarkeit von Codex wird mit der Meldung als Grund belegt

#### Scenario: Andere Einschränkung
- **GIVEN** der Katalog meldet für Codex die Einschränkung „Provider instance is disabled.“
- **WHEN** code-review eine Runde startet
- **THEN** startet kein Codex-Task, und die Nichtverfügbarkeit wird mit dieser Einschränkung als Grund belegt
