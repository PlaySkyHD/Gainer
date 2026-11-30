## MODIFIED Requirements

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
- **AND** bearbeitet der Nutzer sie danach im Ziel-Editor, wird sie zu einem manuellen Ziel ohne diese Angaben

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
- **AND** die Körperziel-ID ist optional und hat keinen Fremdschlüssel
- **AND** der Sync meldet den Fehler wie bei anderen ungültigen Ernährungsdaten als `invalid_payload`

#### Scenario: Berechnetes Ziel im Sync
- **GIVEN** die App sendet ein berechnetes Ziel mit allen Pflichtangaben
- **WHEN** der Server es speichert und ein Gerät den Stand abruft
- **THEN** enthält der Stand dasselbe Ziel mit Herkunft „Calculated“, Rechner-Version, Begründung, Körperziel-ID und der Herleitung als JSON-Objekt
