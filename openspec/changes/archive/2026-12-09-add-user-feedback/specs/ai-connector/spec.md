## ADDED Requirements

### Requirement: Feedback über MCP

Der MCP-Server SHALL das Tool `submit_feedback` mit `category`, `text`, optionalem `area` und `confirmationToken` anbieten. Es MUST vor dem Speichern immer bestätigt werden (Elicitation oder Vorschau mit Token, gebunden an Konto, Art, Bereich und Text) und speichert mit Quelle `mcp` und dem Namen der verbundenen App als Client. Das Tool MUST keine Nutzerdaten selbst anhängen und meldet Erfolg ohne Id.

#### Scenario: Feedback mit Bestätigung
- **GIVEN** eine nur lesend verbundene App ohne Elicitation
- **WHEN** sie `submit_feedback` ohne Token aufruft und danach mit dem Token und identischen Argumenten
- **THEN** speichert der erste Aufruf nichts und liefert Vorschau und Token, der zweite speichert einen Eintrag mit Quelle `mcp` und dem App-Namen als Client und meldet „Feedback gesendet. Danke!“

#### Scenario: Geänderter Text oder fremdes Token
- **GIVEN** ein Token für einen bestimmten Text eines Kontos
- **WHEN** dasselbe Konto mit geändertem Text oder ein anderes Konto mit diesem Token aufruft
- **THEN** wird nichts gespeichert und eine neue Vorschau geliefert

### Requirement: Feedback-Regel für Assistenten

Server-Anweisungen und der Skill `fitness-data-principles` SHALL `submit_feedback` nennen: anbieten, wenn ein Tool scheitert oder der Nutzer ein Problem oder einen Wunsch zu Gainer äußert; den Text vorher zeigen; keine Gesundheitswerte und keine Namen. Die Tabelle „Log and change data“ des Skills MUST das Tool mit Bestätigungspflicht führen und festhalten, dass es auch ohne Schreibrecht gilt.

#### Scenario: Feedback-Regel lesen
- **GIVEN** eine verbundene App mit gültigem Token
- **WHEN** sie die Server-Anweisungen und die `SKILL.md` von `fitness-data-principles` liest
- **THEN** nennen beide `submit_feedback` mit der Regel, und der Test auf existierende Tool-Namen bleibt grün

## MODIFIED Requirements

### Requirement: Schreibrecht verbundener Apps

Schreib-Tools SHALL nur für verbundene Apps mit Schreibrecht sichtbar und aufrufbar sein; einzige Ausnahme ist `submit_feedback`, das jede Verbindung sieht und aufrufen kann. Für ein Token ohne Schreibrecht MUST `tools/list` sonst nur lesende Tools liefern, und der Aufruf eines anderen Schreib-Tools MUST einen Tool-Fehler mit dem Hinweis ergeben, die App mit Schreibrecht neu zu verbinden. Verbindungen, die vor dieser Änderung entstanden, MUST nur lesen dürfen.

#### Scenario: Lesende Verbindung
- **GIVEN** ChatGPT ist nur lesend verbunden
- **WHEN** es `tools/list` abruft und danach `log_water` aufruft
- **THEN** fehlt `log_water` in der Liste, `submit_feedback` steht darin, und der Aufruf von `log_water` schreibt nichts

### Requirement: Keine Doppeleinträge durch Wiederholung

Ein anhängendes Schreib-Tool (`log_food`, `apply_day_template`, `log_water` mit Zugabe, `log_workout`, `shift_training_schedule`, `save_training_plan` beim Anlegen, `submit_feedback`) SHALL bei einem gleichen Aufruf derselben verbundenen App innerhalb von 2 Minuten das vorhandene Ergebnis mit dem Status `AlreadyDone` liefern, ohne erneut zu schreiben. Mit `again` MUST es trotzdem schreiben, sofern das Tool `again` anbietet.

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade `log_water` mit 250 ml für heute aufgerufen
- **WHEN** sie denselben Aufruf nach einer Zeitüberschreitung wiederholt
- **THEN** stehen weiterhin nur 250 ml mehr am Tag und das Ergebnis trägt `AlreadyDone`
- **AND** mit `again` kommen weitere 250 ml hinzu

#### Scenario: Training doppelt gesendet
- **GIVEN** die verbundene App hat gerade das Training von gestern 18:00 Uhr mit `log_workout` eingetragen
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es das Training nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Plan doppelt angelegt
- **GIVEN** die verbundene App hat gerade den Plan „Push“ mit `save_training_plan` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Push“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Plan-ID

#### Scenario: Feedback doppelt bestätigt
- **GIVEN** die verbundene App hat gerade `submit_feedback` mit Token bestätigt
- **WHEN** sie denselben Aufruf mit demselben Token innerhalb von 2 Minuten wiederholt
- **THEN** gibt es das Feedback nur einmal und das Ergebnis trägt `AlreadyDone`
