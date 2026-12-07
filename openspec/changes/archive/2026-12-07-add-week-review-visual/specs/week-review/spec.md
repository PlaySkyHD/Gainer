## MODIFIED Requirements

### Requirement: Zusammenfassung in Sätzen

Das System SHALL bis zu drei sachliche Sätze in fester Reihenfolge bilden: Training, Ernährung, Gewicht; ein Satz MUST entfallen, wenn sein Bereich `null` ist oder nichts zu sagen hat. Die Texte MUST in Dart und C# je an einer Stelle stehen und der Fixture entsprechen. Die Sätze MUST im VoiceOver-Text der Karte „Deine Woche“ und in MCP `summary` stehen; Karte und Sheet zeigen sie nicht sichtbar.

#### Scenario: Volle Woche
- **GIVEN** 3 von 3 Trainingstagen, Volumen +8 %, ein neuer Rekord, Kalorienziel an 4 von 6, Protein an 5 von 6 Tagen, Gewicht −0,3 kg zur Vorwoche und Ziel auf Kurs
- **WHEN** die Zusammenfassung gebildet wird
- **THEN** lautet sie „3 von 3 Trainingstagen, Volumen +8 %, 1 neuer Rekord. Kalorienziel an 4 von 6 Tagen, Protein an 5 von 6. Gewicht −0,3 kg zur Vorwoche, auf Kurs.“

#### Scenario: Sätze nur für VoiceOver
- **GIVEN** eine Vorwoche mit Training und Ernährung
- **WHEN** der Nutzer Karte und Sheet ansieht
- **THEN** steht kein Satz sichtbar da, und VoiceOver liest die Sätze als Teil der Karte

### Requirement: Sheet Wochenrückschau

Das Sheet „Wochenrückschau“ SHALL mit der Vorwoche starten und Zeitraum, ‹ ›, den Tagesstreifen mit Tagesauswahl und die Abschnitte Training, Ernährung, Gewicht, Cardio, Schritte, Wasser mit Icon, Leitzahl und, wo es ein Ziel gibt, Skala zeigen; ohne Daten „Keine Daten“, eine Woche ohne Daten nur „Keine Einträge in dieser Woche“. › MUST bei der Vorwoche, ‹ bei der ersten Woche mit Daten deaktiviert sein. Die Werte MUST aus lokalen Daten kommen und beim nächsten Anzeigen aktuell sein.

#### Scenario: Blättern
- **GIVEN** Daten seit drei Wochen vor der Vorwoche
- **WHEN** der Nutzer das Sheet öffnet und dreimal ‹ tippt
- **THEN** zeigt es die erste Woche mit Daten, ‹ ist deaktiviert und die laufende Woche ist nie erreichbar

#### Scenario: Offline nachgetragen
- **GIVEN** das Gerät ist offline und der Nutzer trägt für den Mittwoch der Vorwoche eine Mahlzeit nach
- **WHEN** er das Sheet erneut öffnet
- **THEN** zählt der Mittwoch als erfasster Tag

#### Scenario: Abschnitte mit Skala
- **GIVEN** eine Woche mit 3 Trainingstagen bei Wochenziel 4
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt der Abschnitt Training ein Icon, die Leitzahl „3/4“ und eine Skala zum Wochenziel, darunter Trainings, Sätze und Volumen

### Requirement: Barrierefreie Wochenrückschau

VoiceOver MUST die Karte als ein Element mit Titel, Zeitraum, Sätzen und Trainingstagen als Taste lesen, × als eigenes Element, jeden Abschnitt des Sheets als ein Element und jede Tagesspalte als Taste mit den Werten des Tages und Auswahlzustand. Ab Textskalierung > 1,5 MUST die Karte ihre Kacheln einspaltig zeigen; bis 2,0 MUST nichts überlaufen. Farbe MUST NOT allein Information tragen.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2,0
- **WHEN** der Nutzer Karte und Sheet öffnet
- **THEN** läuft kein Text über, die Kacheln stehen untereinander und das Sheet zeigt alle Werte

#### Scenario: Tagesspalte mit VoiceOver
- **GIVEN** VoiceOver ist aktiv und am Montag gab es ein Training und 8.432 Schritte
- **WHEN** der Fokus auf die Montagsspalte des Streifens fällt
- **THEN** liest VoiceOver „Montag, 23. November: 1 Training, 8.432 Schritte“ als Taste

## ADDED Requirements

### Requirement: Tagesstreifen

Das Sheet SHALL einen Tagesstreifen mit den Zeilen Training, Kalorien, Protein, Schritte und Cardio und den Spalten Montag bis Sonntag zeigen; Zeilen eines Bereichs, der in der Woche `null` ist, MUST entfallen. Ziele MUST `hit`, `missed`, `noTarget` und nicht erfasst durch die Form unterscheiden; Schritte und Cardio MUST Stufe 1–4 relativ zum Wochenmaximum zeigen, ein Tag ohne Wert bleibt leer.

#### Scenario: Stufen relativ zur Woche
- **GIVEN** Schritte 2.000, 8.000 und 12.000 an drei Tagen und keine an den übrigen
- **WHEN** das Sheet den Streifen zeigt
- **THEN** stehen die drei Tage in Stufe 1, 3 und 4 und die übrigen Zellen sind leer

#### Scenario: Woche nicht lesbar
- **GIVEN** die Woche hat keine Tageswerte, weil die Daten nicht gelesen werden konnten
- **WHEN** das Sheet sie zeigt
- **THEN** erscheint kein Streifen, und die übrige Anzeige folgt den Wochenwerten

### Requirement: Tagesauswahl

Tippen auf eine Spalte des Tagesstreifens SHALL den Tag markieren und darunter seine Werte zeigen; ein Tag ohne Daten zeigt „Keine Einträge“. Erneutes Tippen auf denselben Tag oder ein Wochenwechsel MUST die Auswahl aufheben.

#### Scenario: Tag wählen
- **GIVEN** am Montag ein Training und 2.310 kcal mit getroffenem Kalorienziel
- **WHEN** der Nutzer auf die Montagsspalte tippt
- **THEN** ist der Montag markiert und unter dem Streifen steht „Mo., 23. Nov. · 1 Training · 2.310 kcal (Ziel getroffen)“

#### Scenario: Auswahl aufheben
- **GIVEN** der Montag ist gewählt
- **WHEN** der Nutzer erneut auf den Montag tippt oder die Woche wechselt
- **THEN** ist kein Tag markiert und keine Detailzeile sichtbar
