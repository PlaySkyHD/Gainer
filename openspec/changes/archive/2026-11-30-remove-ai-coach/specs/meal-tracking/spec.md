## MODIFIED Requirements

### Requirement: Mahlzeiten- und Tagessummen

Das System MUST Kilokalorien und vorhandene Makros pro Mahlzeit und Tag deterministisch aus den eigenen Ernährungseinträgen summieren. Für Analytics SHALL an einem Tag mit mindestens einem Ernährungseintrag die Tagebuchsumme gelten; andernfalls darf der vorhandene manuelle Check-in-Tageswert als Legacy-Fallback dienen. Beide Quellen DÜRFEN niemals addiert und als eine Tagesaufnahme ausgegeben werden.

#### Scenario: Tagebuchsumme statt manuellem Legacy-Wert

- **GIVEN** ein Tag besitzt Ernährungseinträge und zusätzlich einen älteren manuellen Kalorienwert im Check-in
- **WHEN** Dashboard oder MCP-Server die Tagesernährung abfragt
- **THEN** verwendet das System nachvollziehbar die Tagebuchsumme und addiert den manuellen Wert nicht hinzu

#### Scenario: Tag ohne Mahlzeiteneinträge

- **GIVEN** ein Tag besitzt keine Ernährungseinträge, aber einen manuellen Check-in-Wert
- **WHEN** die Ernährungskennzahl berechnet wird
- **THEN** bleibt der manuelle Wert als Legacy-Fallback verfügbar und wird als solche Quelle gekennzeichnet

## REMOVED Requirements

### Requirement: Ballaststoffe in Durchschnitten, Übersicht und Coach

**Reason**: Der KI-Coach wird entfernt; die Anforderung erwähnte ihn.

**Migration**: Ersetzt durch „Ballaststoffe in Durchschnitten und Übersicht“ mit gleichem Inhalt ohne Coach.

## ADDED Requirements

### Requirement: Ballaststoffe in Durchschnitten und Übersicht

Durchschnitte SHALL Ballaststoffe über Tage mit Angabe mitteln. Die Übersicht SHALL Ballaststoffe wie die Tageskarte zeigen.

#### Scenario: Durchschnitt über Tage mit Angabe
- **GIVEN** sieben erfasste Tage, davon drei mit 20, 25 und 30 g Ballaststoffen und vier ohne Angabe
- **WHEN** der Nutzer die 7-Tage-Durchschnitte öffnet
- **THEN** zeigt die Zeile „Ballaststoffe“ 25 g

