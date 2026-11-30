## MODIFIED Requirements

### Requirement: Speichern, Offline und Synchronisation

Ziele und Festlegung MUST offline änderbar sein und über den bestehenden Sync-Vertrag mit Versionsprüfung gespeichert werden, nämlich mit Zielplan bzw. Ernährungstag. Dieselbe Mutation-ID MUST NOT doppelt angewendet werden. Die neuen Felder MUST optional sein; fehlen sie, speichert der Server weder Ruhetag-Ziel noch Festlegung. Konflikte laufen über die bestehende Konfliktauflösung. Bei abgelaufener Sitzung MUST die Änderung in der Outbox bleiben.

#### Scenario: Offline festlegen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer für gestern „Ruhetag“ festlegt und danach eine Mahlzeit für gestern erfasst
- **THEN** zeigt die App sofort das Ruhetag-Ziel, die Outbox enthält einen zusammengefassten Stand des Tages, und nach Wiederverbindung hat der Server Einträge und Festlegung

#### Scenario: Abbruch und Retry
- **GIVEN** eine Mutation mit geänderten Zielen wurde gesendet, die Antwort ging aber verloren
- **WHEN** die App dieselbe Mutation erneut sendet
- **THEN** speichert der Server die Änderung genau einmal und die Version steigt nur einmal

#### Scenario: Ältere Mutation ohne neue Felder
- **GIVEN** der Server kennt Ruhetag-Ziele
- **WHEN** eine Mutation für den Zielplan ohne Ruhetag-Felder eintrifft
- **THEN** speichert der Server den Plan ohne Ruhetag-Ziel und lehnt die Mutation nicht ab

#### Scenario: Herleitung beim Zusammenführen
- **GIVEN** eine wartende Änderung und ein fremder Serverstand ändern die Herleitung derselben Zielphase verschieden, auch an verschiedenen Schlüsseln
- **WHEN** die App die Stände zusammenführt
- **THEN** ist es ein sichtbarer Konflikt, weil die Herleitung als ein Wert gilt und die App ihren Inhalt nie mischt oder verändert

### Requirement: Nutzerisolation und keine automatischen Zielwerte

Ziele, Fortschrittswerte und Sync-Changes MUST ausschließlich aus Daten des authentifizierten Nutzers entstehen. Kalorien und Makroverteilung MÜSSEN manuelle Nutzereingaben sein oder per ausdrücklicher Nutzeraktion aus dem Bedarfsrechner stammen (Herkunft „Calculated“). Der Server MUST NOT von selbst Ziele setzen. Weder Request-Metadaten noch AI-Ausgaben DÜRFEN eine Nutzer-ID bestimmen, Zielwerte vorschlagen oder eine mutierende Zieloperation auslösen.

#### Scenario: Fremden Zielplan adressieren

- **GIVEN** Nutzer A kennt die Zielplan-ID von Nutzer B
- **WHEN** Nutzer A sie liest oder verändert
- **THEN** behandelt das Backend sie wie eine nicht vorhandene Ressource und offenbart keine Zielwerte

#### Scenario: Coach nennt abweichende Zielwerte

- **GIVEN** eine AI-Antwort enthält numerische Zielwerte oder eine Aufforderung zum Speichern
- **WHEN** das Backend die Antwort verarbeitet
- **THEN** werden weder Ziele noch Ernährungstag verändert und die Werte werden nicht als Zielvorschlag in die Anwendung übernommen

#### Scenario: Berechnetes Ziel übernehmen

- **GIVEN** der Nutzer übernimmt Ziele aus dem Bedarfsrechner per Tipp in der App oder per bestätigtem MCP-Aufruf
- **WHEN** die App die Zielphase speichert
- **THEN** gilt sie ab heute mit Herkunft „Calculated“, Rechner-Version, Begründung, optionaler Körperziel-ID und Herleitung
- **AND** ändert der Nutzer danach im Ziel-Editor Werte, wird sie zu einem manuellen Ziel ohne diese Angaben

#### Scenario: Berechnetes Ziel unverändert sichern

- **GIVEN** heute gilt eine berechnete Zielphase
- **WHEN** der Nutzer den Ziel-Editor öffnet und sichert, ohne Trainingstag, Ruhetag, Salz oder Ballaststoffe zu ändern, verglichen mit zwei Nachkommastellen wie im Editor
- **THEN** bleibt die Zielphase mit Herkunft, Begründung, Körperziel-ID und Herleitung unverändert, und die App schreibt nichts

### Requirement: Unveränderliche Historie auf dem Server

Eine Mutation des Zielplans MUST nur Tage ab dem Beginn ihrer neuesten Version verändern. Davor darf sie nur das Ende der Version setzen, die den Vortag abdeckt; alle übrigen Felder einschließlich Herkunft und Rechner-Angaben bleiben. Eine gespeicherte Version, die an diesem Tag beginnt, darf geändert werden, eine spätere nur entfernt, solange sie nicht begonnen hat. Alles andere MUST der Server als Konflikt ablehnen. Offline gemachte Änderungen MUST auch Tage später angenommen werden.

#### Scenario: Abgeschlossene Version ändern
- **GIVEN** eine Version vom 01.10. bis 21.10. und eine offene Version ab 22.10.
- **WHEN** eine Mutation die kcal der Version bis 21.10. ändern will
- **THEN** antwortet der Server mit einem Konflikt und speichert nichts

#### Scenario: Neue Version vor der offenen
- **GIVEN** die offene Version beginnt am 22.10.
- **WHEN** eine Mutation eine neue Version ab 20.10. anlegen will
- **THEN** antwortet der Server mit einem Konflikt und speichert nichts

#### Scenario: Berechnete Vorgängerin beenden
- **GIVEN** eine berechnete Version ab 01.08. mit Herleitung
- **WHEN** eine Mutation sie mit derselben Herleitung am 31.08. beendet und ab 01.09. eine neue Version anlegt
- **THEN** speichert der Server beides, und die Vorgängerin behält Herkunft, Körperziel-ID und Herleitung
- **AND** eine Mutation, die dabei Herleitung oder Körperziel-ID der Vorgängerin ändert, ergibt einen Konflikt
- **AND** die Herleitung vergleicht der Server inhaltlich, unabhängig von Schlüsselreihenfolge und Leerraum

### Requirement: Serverseitige Prüfung und Nutzerisolation

Der Server MUST eine Mutation ablehnen, wenn ein Ziel die Regeln für Zielwerte oder für seine Herkunft verletzt oder die Tagesart nicht „Training“ oder „Rest“ ist. Erlaubt sind nur die Herkünfte „Manual“ und „Calculated“; den Inhalt der Herleitung behandelt der Server als undurchsichtig. Ziele und Festlegung MUST nur für den angemeldeten Nutzer lesbar und änderbar sein.

#### Scenario: Ungültige Tagesart
- **WHEN** eine Mutation einen Ernährungstag mit der Tagesart „Refeed“ speichern will
- **THEN** antwortet der Server mit einem Validierungsfehler und speichert nichts

#### Scenario: Fremde Daten
- **GIVEN** Nutzer A und Nutzer B mit je eigenen Zielen
- **WHEN** Nutzer B seine Ziele abruft, nachdem Nutzer A ein Ruhetag-Ziel gespeichert hat
- **THEN** enthält die Antwort für Nutzer B kein Ruhetag-Ziel von Nutzer A

#### Scenario: Regeln für manuelle Ziele
- **WHEN** eine Mutation ein Ziel mit Herkunft „Manual“ und Rechner-Version, Begründung, Körperziel-ID oder Herleitung speichern will
- **THEN** lehnen Server und App das Ziel mit einem Validierungsfehler ab, der das betroffene Feld nennt, und speichern nichts

#### Scenario: Regeln für berechnete Ziele
- **GIVEN** ein Ziel mit Herkunft „Calculated“
- **WHEN** die Rechner-Version (Pflicht, höchstens 80 Zeichen), die Begründung (Pflicht, höchstens 500 Zeichen) oder die Herleitung (Pflicht, JSON-Objekt, höchstens 8 KB als kompaktes UTF-8-JSON) fehlt oder ihre Grenze verletzt
- **THEN** lehnen Server und App das Ziel mit einem Validierungsfehler ab, der das betroffene Feld nennt, und speichern nichts
- **AND** die Körperziel-ID ist optional und hat keinen Fremdschlüssel; ist sie gesetzt, ist sie eine UUID ungleich der leeren
- **AND** der Sync meldet den Fehler wie bei anderen ungültigen Ernährungsdaten als `invalid_payload`

#### Scenario: Größe der Herleitung
- **GIVEN** eine Herleitung mit Emoji, Umlauten, Steuerzeichen und Zahlen
- **WHEN** Server und App ihre Größe prüfen
- **THEN** zählen beide dieselben UTF-8-Bytes, nämlich die von `jsonEncode` der App: Escapes nur für Anführungszeichen, Backslash und Zeichen unter U+0020, Zahlen mit dem gesendeten Text

#### Scenario: Von der Datenbank umformatierte Herleitung
- **GIVEN** eine gespeicherte Herleitung an der 8-KB-Grenze, deren Text die Datenbank verlängert hat, etwa `1e-7` zu `0.0000001`
- **WHEN** ein Gerät oder ein Tool die Ziele liest oder eine Mutation diese Version mit gleichem Inhalt beendet
- **THEN** gelingt beides, weil der Server die Größe nur für eine Herleitung prüft, die er neu oder geändert speichert
- **AND** bei gleichem Inhalt bleibt der gespeicherte Text unverändert

#### Scenario: Berechnetes Ziel im Sync
- **GIVEN** die App sendet ein berechnetes Ziel mit allen Pflichtangaben
- **WHEN** der Server es speichert und ein Gerät den Stand abruft
- **THEN** enthält der Stand dasselbe Ziel mit Herkunft „Calculated“, Rechner-Version, Begründung, Körperziel-ID und der Herleitung als JSON-Objekt
