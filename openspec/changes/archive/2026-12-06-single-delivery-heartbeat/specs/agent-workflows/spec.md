## MODIFIED Requirements

### Requirement: Heartbeat bei Batches
Bei persistentem Scheduler SHALL der verantwortliche Thread zu Batchbeginn oder bei angekündigter Abwesenheit während eigenständiger Delivery einen eigenen Heartbeat alle 30 Minuten einrichten oder wiederverwenden. Dessen Prompt SHALL den Laufdatensatz nennen. Er SHALL PRs verknüpfen, belegten Stillstand über 20 Minuten sicher fortsetzen, autorisierte Folgeschritte gegen Doppelstart sichern und sich nach Abschluss löschen. PR-Watches und Freigabegrenzen SHALL erhalten bleiben.

#### Scenario: Gestoppte Session wird angestoßen
- **GIVEN** eine Batch-Session hat ihren Turn nach einem Teilskill beendet, ohne PR-Watch und ohne Abschlussbericht, und ist laut Laufzeit seit über 20 Minuten inaktiv, ohne offene Nutzerfrage, Pause oder Refinement-Blocker
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** stößt er die Session mit dem Stand aus dem Laufdatensatz an, ohne einen zweiten PR oder Worktree anzulegen

#### Scenario: Session wartet auf Nutzerantwort
- **GIVEN** eine Hybrid-Session wartet ohne PR-Watch seit über 20 Minuten auf eine Antwort des Nutzers
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** meldet er die offene Frage und stößt die Session nicht an

#### Scenario: Nach Endbericht gelöscht
- **GIVEN** der Orchestrator hat den Endbericht des Batches erstellt und kein ausdrücklich beauftragter Folgeschritt ist offen
- **WHEN** der Heartbeat das nächste Mal ausgelöst wird
- **THEN** löscht er sich selbst und startet keinen weiteren Schritt

#### Scenario: Abwesenheit während eigenständiger Delivery
- **GIVEN** eine beauftragte eigenständige Delivery läuft und ein persistenter Scheduler ist verfügbar
- **WHEN** der Nutzer im laufenden Auftrag Abwesenheit ankündigt
- **THEN** richtet die Delivery ohne weitere Erinnerung einen an ihren Thread gebundenen Heartbeat alle 30 Minuten ein und berichtet Intervall und nächsten Termin
- **AND** dessen Prompt nennt Issue, Lauf-ID, zuständige Session-ID und den absoluten, über `git rev-parse --path-format=absolute --git-common-dir` aufgelösten Pfad `<git-common-dir>/agent-delivery/<issue>.json`; Scheduler-ID und Zuständigkeit stehen im eigenen Laufdatensatz

#### Scenario: Wiederholte Ankündigung oder Wiederaufnahme
- **GIVEN** der eigene Lauf besitzt bereits einen Heartbeat mit gespeicherter Scheduler-ID und Zuständigkeit
- **WHEN** der Nutzer erneut Abwesenheit ankündigt oder die Delivery wiederaufgenommen wird
- **THEN** verwendet oder aktualisiert die Delivery denselben Heartbeat und übernimmt keine fremde Aufgabe

#### Scenario: Batch-Kind und aktiver Watch
- **GIVEN** eine Issue-Session wird bereits durch einen Batch mit Heartbeat überwacht und wartet auf ihren PR-Watch
- **WHEN** der Nutzer Abwesenheit ankündigt oder der Heartbeat ausgelöst wird
- **THEN** bleibt der Batch Eigentümer; die Kind-Session richtet keinen zweiten Heartbeat ein und der Tick startet weder einen zweiten Watch noch einen Arbeitslauf
- **AND** ein eigenständiger Lauf mit demselben Watch-Zustand richtet einen gemäß Abwesenheits-Trigger noch fehlenden Heartbeat trotzdem ein

#### Scenario: Aktive Arbeit und verknüpfte PRs
- **GIVEN** der überwachte Lauf arbeitet aktiv oder wartet auf einen PR-Watch
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** verknüpft er nur neue PRs und startet keine doppelte Arbeit; CI- und Review-Ereignisse verbleiben beim PR-Watch

#### Scenario: Einzel-Delivery nach belegtem Stillstand
- **GIVEN** die Laufzeit belegt über 20 Minuten Inaktivität einer beendeten Einzel-Session ohne Watch, Endbericht, offene Nutzerfrage, Pause oder Refinement-Blocker
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** stößt er den bestehenden Lauf mit seinem Laufdatensatz, Worktree und PR an
- **AND** Chat-Schweigen oder Dateizeitstempel allein gelten nicht als Aktivitätsbeleg

#### Scenario: Fertiger oder endgültig blockierter Batch-Schritt
- **GIVEN** ein Batch-Schritt ist fertig oder endgültig blockiert und ein nächster unabhängiger Schritt der eingefrorenen Auswahl ist autorisiert
- **WHEN** der Heartbeat die Fortsetzung prüft
- **THEN** prüft er die Nutzungsgrenze eines gegebenenfalls konfigurierten Pacers und startet den nächsten Schritt nach dem bestehenden Batch-Vertrag

#### Scenario: Pause oder Refinement-Blocker
- **GIVEN** der Nutzer hat ausdrücklich pausiert oder der Lauf meldet `blocked-needs-refinement`
- **WHEN** der Heartbeat ausgelöst wird oder Abwesenheit angekündigt wird
- **THEN** meldet er den Zustand und stößt die Session nicht an; Abwesenheit hebt weder Pause noch offene Fragen auf

#### Scenario: Kein persistenter Scheduler
- **GIVEN** die Laufzeit bietet keinen persistenten Scheduler
- **WHEN** ein Batch beginnt oder während eigenständiger Delivery Abwesenheit angekündigt wird
- **THEN** entfällt der Heartbeat mit gemeldeter Einschränkung, ohne eigenen Poll- oder Sleep-Prozess

#### Scenario: Kein Folgeschritt beauftragt
- **GIVEN** der Nutzer hat nur Delivery und seine Abwesenheit mitgeteilt
- **WHEN** die Delivery abgeschlossen ist
- **THEN** leitet der Heartbeat daraus keine neue Arbeit und keinen Sessionstart ab

#### Scenario: Beauftragter Folgeschritt nach Delivery
- **GIVEN** ein ausdrücklicher Folgeauftrag samt UTC-Auftragsdatum, Startbedingung und gewünschter Sessionform ist im Laufdatensatz und Heartbeat-Prompt festgehalten
- **WHEN** die Startbedingung „nach Merge“ mit bestätigtem Merge, abgeschlossener Delivery einschließlich Retro und ohne fachlichen Blocker erfüllt ist
- **THEN** übergibt der Heartbeat genau diesen Auftrag, unter Beachtung eines konkreten engeren Nutzerauftrags und nach Prüfung einer gegebenenfalls konfigurierten Nutzungsgrenze
- **AND** er speichert pro Folgeschritt einen stabilen Schlüssel und vor dem Launch `pending` → `starting`, danach `started` mit zurückgegebener Session-ID dauerhaft

#### Scenario: Wiederholter Tick oder unklarer Launch
- **GIVEN** ein Folgeschritt steht auf `starting` oder `started`, oder der Launch-Ausgang ist unklar
- **WHEN** ein weiterer Tick die Übergabe prüft
- **THEN** gleicht er den gespeicherten Zustand mit der Laufzeit ab und übernimmt eine vorhandene Session; einen unklaren Ausgang klärt er oder meldet ihn als Blocker, statt blind erneut zu starten

#### Scenario: Release-Vorbereitung in eigener Session
- **GIVEN** der Nutzer hat nach Delivery ausdrücklich eine eigene Session zur Release-Vorbereitung beauftragt
- **WHEN** die Übergabe bestätigt ist
- **THEN** bearbeitet die neue Session den Auftrag; der Threadstart führt keinen Release-Dispatch aus
- **AND** Draft und Dispatch verlangen weiterhin ausdrückliche Zustimmung zu konkreter Version, SHA und Notes gemäß „Release nur nach Zustimmung des Nutzers“

#### Scenario: Endbericht mit noch offener Übergabe
- **GIVEN** der Delivery-Endbericht liegt vor, aber ein ausdrücklich beauftragter Folgeschritt ist noch offen
- **WHEN** der Heartbeat ausgelöst wird
- **THEN** bleibt er für die autorisierte Übergabe zuständig und löscht sich erst nach bestätigter Übergabe; spätere Ticks starten keine zweite Session

#### Scenario: Endgültiger Abbruch oder bestätigte Übergabe
- **GIVEN** der Lauf hat seinen Endbericht ohne offenen Folgeschritt erstellt, den Folgeschritt bestätigt übergeben oder ist endgültig mit gemeldetem Blocker abgebrochen
- **WHEN** der eigene Heartbeat aufgeräumt wird
- **THEN** wird ausschließlich dieser Heartbeat gelöscht; endgültig blockierte Delivery startet keinen automatischen Folgeschritt und spätere Ticks erzeugen weder neue PRs noch Worktrees oder Übergaben
