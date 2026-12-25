## ADDED Requirements

### Requirement: Pausen über MCP

Der MCP-Server SHALL mit `save_training_break` eine Pause anlegen oder ändern und mit `delete_training_break` löschen, nach den Regeln der App. Betrifft der Aufruf eine vorhandene Pause, MUST er die Bestätigung einholen; dieselbe Pause noch einmal ergibt `Unchanged`. Beide Tools MUST ablehnen, solange das Schreibgerät ein Protokoll unter `SyncProtocol.TrainingBreaksVersion` spricht. `reschedule_workout` MUST einen Pausentag als Ziel ablehnen.

#### Scenario: Pause anlegen und ändern
- **GIVEN** Nutzer A hat feste Tage ohne Pause, Nutzer B einen eigenen Rhythmus mit Pause
- **WHEN** die verbundene App von Nutzer A `save_training_break` für nächste Woche aufruft und danach das Ende um zwei Tage verlängert
- **THEN** entsteht die Pause ohne Rückfrage, die Änderung verlangt eine Bestätigung, und die Pause von Nutzer B bleibt unverändert

#### Scenario: Ziel in der Pause
- **GIVEN** Nutzer A hat am Freitag eine Pause
- **WHEN** die verbundene App `reschedule_workout` mit Ziel Freitag aufruft
- **THEN** lehnt das Tool ab und nennt die Pause

### Requirement: Wochenserie und Pausen lesen über MCP

`get_training_schedule` und `get_training_today` SHALL alle Pausen, je Tag die Zugehörigkeit zu einer Pause, entfallene Trainings und bei einem Wochenziel die Wochenserie wie die App liefern. `get_week_review` SHALL die Serie bis zum Ende der Woche und die pausierte Woche nennen. Die Daten MUST nur vom angemeldeten Nutzer stammen.

#### Scenario: Serie lesen
- **GIVEN** Nutzer A hat das Wochenziel 1 und in den drei Vorwochen je ein Training, Nutzer B andere Trainings
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** nennt das Ergebnis die Serie 3 und nichts von Nutzer B

### Requirement: Kein Grund einer Pause

Tool-Beschreibungen, Server-Anweisungen und Skills MUST Assistenten anweisen, nicht nach dem Grund einer Pause zu fragen und keinen zu speichern. Sie MUST NOT die Wochenserie als Druckmittel nutzen oder vor ihrem Ende warnen.

#### Scenario: Nutzer möchte pausieren
- **GIVEN** der Nutzer sagt dem Assistenten „Ich trainiere nächste Woche nicht“
- **WHEN** der Assistent nach den Anweisungen des Servers handelt
- **THEN** trägt er nach der Zusage des Nutzers die Pause ein, ohne nach dem Grund zu fragen
