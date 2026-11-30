## REMOVED Requirements

### Requirement: Nutzerisolation und keine automatischen Zielwerte

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Nutzerisolation und ausschließlich manuelle Zielwerte“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Nutzerisolation und ausschließlich manuelle Zielwerte

Ziele, Fortschrittswerte und Sync-Changes MUST ausschließlich aus Daten des authentifizierten Nutzers entstehen. Kalorien und Makroverteilung MÜSSEN manuelle Nutzereingaben sein. Weder Request-Metadaten noch AI-Ausgaben DÜRFEN eine Nutzer-ID bestimmen, Zielwerte vorschlagen oder eine mutierende Zieloperation auslösen.

#### Scenario: Fremden Zielplan adressieren

- **GIVEN** Nutzer A kennt die Zielplan-ID von Nutzer B
- **WHEN** Nutzer A sie liest oder verändert
- **THEN** behandelt das Backend sie wie eine nicht vorhandene Ressource und offenbart keine Zielwerte

#### Scenario: KI-Antwort nennt abweichende Zielwerte

- **GIVEN** eine AI-Antwort enthält numerische Zielwerte oder eine Aufforderung zum Speichern
- **WHEN** das Backend die Antwort verarbeitet
- **THEN** werden weder Ziele noch Ernährungstag verändert und die Werte werden nicht als Zielvorschlag in die Anwendung übernommen

