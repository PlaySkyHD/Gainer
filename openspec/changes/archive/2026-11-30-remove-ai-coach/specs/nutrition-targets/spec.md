## REMOVED Requirements

### Requirement: Nutzerisolation und keine automatischen Zielwerte

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Nutzerisolation und keine Zielwerte aus der KI“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Nutzerisolation und keine Zielwerte aus der KI

Ziele, Fortschrittswerte und Sync-Changes MUST ausschließlich aus Daten des authentifizierten Nutzers entstehen. Kalorien und Makroverteilung MÜSSEN manuelle Nutzereingaben sein oder per ausdrücklicher Nutzeraktion aus dem Bedarfsrechner stammen (Herkunft „Calculated“). Der Server MUST NOT von selbst Ziele setzen. Weder Request-Metadaten noch AI-Ausgaben DÜRFEN eine Nutzer-ID bestimmen, Zielwerte vorschlagen oder eine mutierende Zieloperation auslösen.

#### Scenario: Fremden Zielplan adressieren

- **GIVEN** Nutzer A kennt die Zielplan-ID von Nutzer B
- **WHEN** Nutzer A sie liest oder verändert
- **THEN** behandelt das Backend sie wie eine nicht vorhandene Ressource und offenbart keine Zielwerte

#### Scenario: KI-Antwort nennt abweichende Zielwerte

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
