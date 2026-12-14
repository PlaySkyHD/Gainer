## ADDED Requirements

### Requirement: Antwort und Auflösen eines Review-Threads per Skript
Agents SHALL auf einen Inline-Review-Kommentar über `leaving-pr-comments/scripts/reply_review_comment.py` antworten. Mit `--resolve` SHALL das Skript erst nach erfolgreicher Antwort genau den Thread auflösen, dessen Kommentare die übergebene Kommentar-ID enthalten. Scheitert die Antwort oder ist der Thread nicht eindeutig, SHALL es nichts auflösen und mit Exit 1 enden. Ungültige Eingaben und Body-Dateien außerhalb von Arbeits- und Temp-Verzeichnis SHALL es vor jedem API-Aufruf ablehnen.

#### Scenario: Nur der Thread des beantworteten Kommentars wird gelöst
- **GIVEN** ein PR hat zwei offene Review-Threads und der Agent antwortet auf den Top-Level-Kommentar des ersten
- **WHEN** er das Skript mit `--resolve` und dieser Kommentar-ID aufruft
- **THEN** postet das Skript die Antwort, löst nur den ersten Thread und gibt `reply_url`, `thread_id` und `resolved: true` aus

#### Scenario: Gescheiterte Antwort löst nichts
- **GIVEN** der Antwort-Aufruf schlägt fehl oder liefert keine `html_url`
- **WHEN** das Skript mit `--resolve` läuft
- **THEN** sucht und löst es keinen Thread und endet mit Exit 1

#### Scenario: Kein oder mehrdeutiger Thread
- **GIVEN** die Antwort wurde gepostet, aber kein Thread oder mehr als ein Thread enthält die Kommentar-ID
- **WHEN** das Skript den Thread sucht
- **THEN** löst es keinen Thread und endet mit Exit 1

#### Scenario: Thread auf einer späteren Seite
- **GIVEN** der passende Thread steht erst auf der zweiten Seite von `reviewThreads`
- **WHEN** das Skript den Thread sucht
- **THEN** folgt es `pageInfo.endCursor` und löst diesen Thread

#### Scenario: Bereits gelöster Thread
- **GIVEN** der Thread mit der Kommentar-ID ist schon gelöst
- **WHEN** das Skript mit `--resolve` läuft
- **THEN** ruft es `resolveReviewThread` nicht auf und meldet `resolved: true`

#### Scenario: Body-Datei außerhalb erlaubter Verzeichnisse
- **GIVEN** die Body-Datei liegt außerhalb von Arbeits- und Temp-Verzeichnis
- **WHEN** das Skript startet
- **THEN** endet es mit Exit 1, ohne die GitHub-API aufzurufen
