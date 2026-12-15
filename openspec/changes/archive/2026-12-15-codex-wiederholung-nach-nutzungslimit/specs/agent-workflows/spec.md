## ADDED Requirements

### Requirement: Codex-Wiederholung nach Nutzungslimit mit Reset-Zeit
code-review SHALL einen Codex-Task, der mit einem Nutzungslimit samt Reset-Uhrzeit scheitert, genau einmal mit der neuen `clientRequestId` `review-<issue>-codex-round<n>-retry1` wiederholen, wenn die Uhrzeit höchstens 30 Minuten nach Abschluss des Claude-Reviews liegt, und frühestens ab der Minute nach ihr, geprüft mit `date`. Liegt die Uhrzeit später, ist sie ohne Datum schon vorbei oder scheitert die Wiederholung, SHALL Codex als nicht verfügbar mit Grund belegt werden.

#### Scenario: Reset in wenigen Minuten
- **GIVEN** der Codex-Task einer Runde scheitert mit einem Nutzungslimit, dessen Reset-Uhrzeit wenige Minuten nach Abschluss des Claude-Reviews liegt
- **WHEN** code-review die Runde fortsetzt
- **THEN** startet genau ein neuer Codex-Task mit der Endung `-retry1`, frühestens ab der Minute nach der Uhrzeit laut `date`

#### Scenario: Reset zu spät oder schon vorbei
- **GIVEN** die genannte Reset-Uhrzeit liegt mehr als 30 Minuten nach Abschluss des Claude-Reviews oder ist ohne Datum bereits vorbei
- **WHEN** code-review die Runde abschließt
- **THEN** startet keine Wiederholung, und die Nichtverfügbarkeit von Codex wird mit Meldung und Uhrzeit als Grund belegt

#### Scenario: Wiederholung scheitert erneut
- **GIVEN** der Wiederholungstask mit der Endung `-retry1` scheitert ebenfalls
- **WHEN** code-review die Runde abschließt
- **THEN** startet keine weitere Wiederholung, und die Nichtverfügbarkeit von Codex wird mit Grund belegt
