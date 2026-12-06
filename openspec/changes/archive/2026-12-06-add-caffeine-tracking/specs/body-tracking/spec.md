# body-tracking

## ADDED Requirements

### Requirement: Koffein-Einstellungen im Profil

Das Profil SHALL optional die Halbwertszeit (1,5 bis 10 h in 0,5-h-Schritten), die Schlafenszeit (Uhrzeit in ganzen Minuten) und die Toleranz (0 bis 200 mg in 5-mg-Schritten) speichern; leer MUST als 5 h, 23:00 und 30 mg wirken. Die Felder MUST wie die übrigen Profilfelder einzeln synchronisiert werden. App und Server MUST Werte außerhalb der Grenzen oder Schritte ablehnen.

#### Scenario: Einstellen und synchronisieren
- **GIVEN** Nutzer A hat keine Koffein-Einstellungen
- **WHEN** er die Halbwertszeit auf 6,5 h und die Schlafenszeit auf 22:30 setzt
- **THEN** sind diese Werte auch auf seinem zweiten Gerät und über MCP wirksam, die Toleranz bleibt 30 mg

#### Scenario: Ungültige Werte
- **WHEN** die App oder der Server eine Halbwertszeit von 1 h, 10,5 h oder 5,2 h oder eine Toleranz von 205 mg oder 12 mg speichern soll
- **THEN** wird nichts gespeichert und das Feld als ungültig gemeldet

#### Scenario: Ältere App
- **GIVEN** das Profil hat eine Halbwertszeit von 7 h
- **WHEN** eine App ohne Koffein-Einstellungen die Größe ändert
- **THEN** bleibt die Halbwertszeit 7 h

### Requirement: Koffein-Einstellungen bedienen

Die App SHALL die drei Einstellungen in einer Gruppe „Koffein“ auf „Persönliche Daten“ zeigen, mit dem wirksamen Wert und dem Hinweis auf den Standard, und aus dem Koffein-Sheet über „Einstellungen“ erreichbar machen. Jede Änderung MUST sofort im Profil gespeichert werden.

#### Scenario: Aus dem Sheet
- **GIVEN** das Koffein-Sheet ist offen
- **WHEN** der Nutzer „Einstellungen“ wählt und die Toleranz auf 50 mg setzt
- **THEN** zeigt das Sheet danach die Toleranzlinie bei 50 mg
