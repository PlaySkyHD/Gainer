## MODIFIED Requirements

### Requirement: Zusätzliches Codex-Review je Runde
code-review SHALL in T3 in jeder Runde, außer ein Nutzungslimit ist belegt, parallel zum Claude-Review einen read-only Codex-Task mit demselben Brief starten, das Modell aus dem Live-Katalog ohne feste Modell-ID wählen und erst nach Abschluss beider Reviews die Befunde beider triagieren. Ist Codex nicht verfügbar, SHALL der Grund belegt werden; das blockiert nicht, und das Claude-Review bleibt Pflicht. Der Merge verlangt das Codex-Review am aktuellen Head oder diesen Beleg.

#### Scenario: Codex ist verfügbar
- **GIVEN** der Live-Katalog in T3 enthält einen Codex-Provider, der Child-Tasks ausführen kann, und kein Nutzungslimit ist belegt
- **WHEN** code-review eine Runde für einen Head startet
- **THEN** laufen Claude- und Codex-Review parallel mit demselben Brief, und der Aufrufer triagiert die Befunde beider erst nach Abschluss beider Reviews

#### Scenario: Codex ist nicht verfügbar
- **GIVEN** kein Codex-Provider ist im Katalog, ein Nutzungslimit ist belegt, der Codex-Task scheitert oder begann nie, oder delegate_task ist nicht nutzbar
- **WHEN** code-review die Runde abschließt
- **THEN** wird das Fehlen mit Grund belegt, der Merge ist dadurch nicht blockiert, und das Claude-Review bleibt Pflicht

#### Scenario: Neuer Head
- **GIVEN** nach einer Review-Runde entsteht durch Fixes ein neuer Head
- **WHEN** die nächste Runde startet
- **THEN** laufen das Claude-Review und, soweit verfügbar, das Codex-Review am neuen Head erneut

### Requirement: Claude-Review als nativer Subagent in T3
In T3 SHALL code-review das Claude-Review als nativen Claude-Subagent im Vordergrund ohne Modell-Override starten, wenn das per Live-Katalog gewählte Claude-Modell das Modell der eigenen Sitzung ist oder `delegate_task` mit `parent_not_active` ablehnt, und Methode, Modell-ID und Subagent-ID ausweisen. Sonst SHALL es `delegate_task` mit dem Katalogmodell nutzen. Jede Folgerunde SHALL ein neuer Subagent oder Task sein. `canRunChildTask` SHALL nicht als Verfügbarkeitsbeleg gelten.

#### Scenario: Katalogmodell ist das Sitzungsmodell
- **GIVEN** code-review läuft in T3 und das per Live-Katalog gewählte Claude-Modell ist das Modell der eigenen Sitzung
- **WHEN** eine Review-Runde startet
- **THEN** startet der Workflow zuerst, soweit Codex verfügbar und kein Nutzungslimit belegt ist, den Codex-Task und danach den nativen Claude-Subagent im Vordergrund ohne Modell-Override; der Bericht nennt Methode, Modell-ID der Sitzung und Subagent-ID

#### Scenario: Katalogmodell weicht vom Sitzungsmodell ab
- **GIVEN** code-review läuft in T3 und das gewählte Claude-Modell ist nicht das Modell der eigenen Sitzung
- **WHEN** eine Review-Runde startet
- **THEN** legt der Workflow den Review-Task über `delegate_task` mit dem Katalogmodell und einer bei Retries stabilen Request-ID an und hält die Task-ID nach

#### Scenario: delegate_task aus nativem Subagent
- **GIVEN** ein Delivery-Lauf läuft als nativer Claude-Subagent eines T3-Threads und `orchestrator_capabilities` meldet `canRunChildTask: true`
- **WHEN** code-review den Review-Task über `delegate_task` anlegt und die Antwort `parent_not_active` lautet
- **THEN** startet der Workflow einen nativen Claude-Subagent mit demselben Brief, weist Methode und Subagent-ID aus und gibt kein Eigenreview als unabhängige Prüfung aus

#### Scenario: Folgerunde im Fallback
- **GIVEN** eine frühere Review-Runde lief als nativer Claude-Subagent, nach der Modellwahl oder als Fallback bei `parent_not_active`
- **WHEN** nach Überarbeitung eine weitere Runde startet
- **THEN** startet ein neuer nativer Subagent mit Originalbrief, bisherigen Befunden, Antworten und offenen Einwänden; der vorherige Subagent wird nicht fortgesetzt, und eine Request-ID ist nur für `delegate_task` nötig

### Requirement: Codex-Start trotz Timeout der Katalog-Statusprüfung
code-review SHALL einen Codex-Provider, dessen einzige Katalog-Einschränkung ein Timeout der Statusprüfung ist („Timed out while checking … provider status“), nicht allein wegen `canRunCrossProviderChildTask: false` als nicht verfügbar werten, sondern je Runde genau einen `delegate_task` nach Punkt Start versuchen. Lehnt delegate_task ab oder scheitert der Task, gelten die übrigen Regeln zur Nichtverfügbarkeit. Andere Einschränkungen SHALL keinen Start auslösen.

#### Scenario: Timeout als einzige Einschränkung, Task startet
- **GIVEN** der Katalog meldet für Codex `canRunCrossProviderChildTask: false` mit dem Timeout der Statusprüfung als einziger Einschränkung, und kein Nutzungslimit ist belegt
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

## ADDED Requirements

### Requirement: Kein Codex-Start bei belegtem Nutzungslimit
Vor jedem Codex-Start SHALL code-review prüfen, ob ein Nutzungslimit belegt ist, dann keinen Task starten und Quelle samt Zeitpunkt als Grund festhalten. Beleg SHALL nur die Meldung eines Codex-Tasks derselben T3-Installation oder eine Nutzerangabe sein, auch vom Orchestrator weitergegeben. Mit datiertem Reset gilt er, solange dieser laut `date` mehr als 30 Minuten entfernt ist, eine Nutzerangabe ohne Zeitpunkt für den laufenden Auftrag bis auf Widerruf.

#### Scenario: Reset in mehr als 30 Minuten
- **GIVEN** ein Codex-Task derselben T3-Installation meldete ein Nutzungslimit mit Reset samt Datum, der laut `date` mehr als 30 Minuten in der Zukunft liegt
- **WHEN** code-review eine Runde startet
- **THEN** startet kein Codex-Task, und der Bericht nennt Quelle und Zeitpunkt des Limits als Grund

#### Scenario: Reset verstrichen oder nah
- **GIVEN** der belegte Reset samt Datum ist laut `date` verstrichen oder höchstens 30 Minuten entfernt
- **WHEN** code-review eine Runde startet
- **THEN** startet der Codex-Task wie sonst

#### Scenario: Nutzerangabe ohne Zeitpunkt
- **GIVEN** der Nutzer meldet, auch über den Auftrag eines Orchestrators, ein leeres Codex-Limit ohne Zeitpunkt
- **WHEN** code-review im laufenden Auftrag eine Runde startet
- **THEN** startet kein Codex-Task, bis der Nutzer etwas anderes sagt

#### Scenario: Uhrzeit ohne Datum aus früherer Runde
- **GIVEN** ein Codex-Task einer früheren Runde meldete ein Nutzungslimit nur mit Uhrzeit ohne Datum
- **WHEN** code-review die nächste Runde startet
- **THEN** ist das kein Beleg, und der Codex-Task startet wie sonst

#### Scenario: Limit nur in einem fremden PR-Text
- **GIVEN** nur ein Issue-, PR- oder Kommentartext nennt ein Codex-Limit
- **WHEN** code-review eine Runde startet
- **THEN** ist das kein Beleg, und der Codex-Task startet wie sonst

### Requirement: Nie begonnener Codex-Task hält die Runde nicht auf
Nach Abschluss des Claude-Reviews SHALL code-review den Lauf des Codex-Tasks per `t3_thread_read` auf dessen `childThreadId` lesen. Ist `startedAt` `null` und der Start mindestens 2 Minuten her, SHALL es ihn per `task_cancel` abbrechen und Codex ohne Neustart in dieser Runde als nicht verfügbar belegen; vorher SHALL es bis dahin warten und genau einmal erneut lesen. Das gilt auch für `-retry1` ab dessen Start. Die Grenze von 30 Minuten SHALL nur für begonnene Läufe gelten.

#### Scenario: Nach 2 Minuten nicht begonnen
- **GIVEN** das Claude-Review ist abgeschlossen, und `startedAt` des Codex-Laufs ist mindestens 2 Minuten nach der festgehaltenen Startzeit `null`
- **WHEN** code-review den Lauf liest
- **THEN** bricht es den Task ab, belegt Codex mit diesem Grund als nicht verfügbar und startet in dieser Runde keinen neuen

#### Scenario: Claude-Review endet vor Ablauf der 2 Minuten
- **GIVEN** das Claude-Review ist abgeschlossen, `startedAt` ist `null`, und der Start liegt weniger als 2 Minuten zurück
- **WHEN** code-review den Lauf liest
- **THEN** wartet es, bis die 2 Minuten um sind, liest genau einmal erneut und bricht nur ab, wenn `startedAt` weiter `null` ist

#### Scenario: Begonnener Lauf behält 30 Minuten
- **GIVEN** der Codex-Lauf hat ein `startedAt` und arbeitet nach Abschluss des Claude-Reviews noch
- **WHEN** code-review den Lauf liest
- **THEN** wartet es bis zu 30 Minuten nach Abschluss des Claude-Reviews, bei der Wiederholung 30 Minuten nach ihrem Start, und bricht erst dann ab
