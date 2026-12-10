## ADDED Requirements

### Requirement: Nachgetragene Einheiten

Eine über den Assistenten nachgetragene Einheit (Quelle `manual`) MUST in Tagebuch, Kalender, Statistiken und Detailansicht wie jede andere erscheinen. Die Detailansicht MUST an der Stelle der Import-Zeile die Zeile „Nachgetragen“ mit dem Namen der App zeigen und Apple-Health- und Strava-Zeilen behalten. Ohne Signal in der Pulsreihe MUST der gespeicherte Ø-Puls als „Ø … bpm“ erscheinen; ohne ihn fehlt die Angabe. Der Health-Import MUST sie wie jede Einheit als belegt zählen.

#### Scenario: Herkunft in der Detailansicht
- **GIVEN** ein über Claude nachgetragener Lauf
- **WHEN** der Nutzer die Detailansicht öffnet
- **THEN** steht dort „Nachgetragen“ mit „Claude“, darunter „In Apple Health sichern“ und bei verbundenem Strava „An Strava senden“

#### Scenario: Ø-Puls ohne Pulsreihe
- **GIVEN** ein nachgetragener Lauf mit 30 min und Ø-Puls 140, aber ohne Pulsreihe
- **WHEN** der Nutzer Trainings-Tagebuch, Kalender und Detailansicht öffnet
- **THEN** steht in Tagebuch und Kalender neben der Dauer „Ø 140 bpm“, und die Kennzahlen zeigen beim Ø-Puls „140 bpm“
- **AND** ein nachgetragener Lauf ohne Ø-Puls zeigt nur die Dauer und in den Kennzahlen „–“, nie „Ø 0 bpm“

#### Scenario: Späterer Import desselben Laufs
- **GIVEN** ein nachgetragener Lauf von gestern 18:00 bis 18:30
- **WHEN** Apple Health später das Workout der Uhr von 18:01 bis 18:31 liefert
- **THEN** überspringt die App es als Überschneidung (`skippedOverlap`), und es bleibt bei der nachgetragenen Einheit

## MODIFIED Requirements

### Requirement: Cardio automatisch in Apple Health sichern

Mit „Trainings automatisch sichern“ (standardmäßig an) MUST die App eigene beendete Cardio-Einheiten nach dem Speichern ohne Nutzeraktion exportieren, geänderte Export-Inhalte mit höherer Version ersetzen, ohne Puls, Distanz oder Energie doppelt zu hinterlassen, und gelöschte exportierte Einheiten in Apple Health löschen. Importierte (`healthKit`) und nachgetragene (`manual`) Einheiten MUST NOT automatisch exportiert werden. Fehler DÜRFEN Beenden und Speichern nicht abbrechen.

#### Scenario: Einheit nach dem Speichern sichern
- **GIVEN** der Schalter ist an und Gainer darf Workouts schreiben
- **WHEN** der Nutzer eine Cardio-Einheit beendet
- **THEN** exportiert die App sie ohne weiteren Tipp und die Detailansicht zeigt „In Apple Health gesichert“

#### Scenario: Geänderte Einheit ersetzen
- **GIVEN** eine exportierte Einheit
- **WHEN** der Nutzer ihre Distanz ändert
- **THEN** exportiert die App sie mit höherer Version neu, HealthKit ersetzt das Workout und die Proben der alten Version werden entfernt
- **AND** eine Änderung nur der Notiz schreibt nichts nach Apple Health

#### Scenario: Erneuter Export einer geänderten Einheit scheitert
- **GIVEN** eine exportierte Einheit, deren Distanz der Nutzer geändert hat
- **WHEN** der erneute Export nach Apple Health scheitert
- **THEN** zeigt die Detailansicht die Einheit nicht als gesichert, sondern den fehlgeschlagenen Export mit Wiederholungsmöglichkeit
- **AND** die App behält Sync-Identifier und Version des früheren Exports, damit ein späterer Export ihn ersetzt und eine Löschung ihn findet

#### Scenario: Entfernen ersetzter Proben scheitert
- **GIVEN** eine geänderte Einheit, deren neues Workout Apple Health schon hält
- **WHEN** das Abfragen oder Löschen der Puls-, Distanz- oder Energieproben der alten Version scheitert
- **THEN** meldet der Export einen Fehler statt „gesichert“, die Detailansicht zeigt den fehlgeschlagenen Export und der nächste automatische Lauf versucht es erneut, auch bei unveränderten Inhalten
- **AND** jeder Exportaufruf, auch bei schon vorhandener Version, löscht nur Gainers eigene Proben dieser Einheit mit anderer Version, erkannt an Gainers eigenem Metadaten-Schlüssel, bis keine ersetzte Probe mehr übrig ist
- **AND** scheitert schon das Abfragen der alten Proben, bricht der Export ab, bevor er etwas schreibt

#### Scenario: Gelöschte Einheit entfernen
- **GIVEN** eine exportierte Einheit
- **WHEN** der Nutzer sie in Gainer löscht
- **THEN** löscht die App Gainers Workout mit dessen Sync-Identifier samt zugeordneten Proben aus Apple Health

#### Scenario: Einheit nach gescheitertem Export löschen
- **GIVEN** ein Export einer Einheit scheiterte, nachdem Apple Health Workout oder Proben schon gespeichert haben kann
- **WHEN** der Nutzer die Einheit in Gainer löscht
- **THEN** löscht die App über die im Ledger vermerkte Kennung Gainers Workout und alle Gainer-Proben dieser Einheit, auch solche ohne Workout
- **AND** scheitert das, bleibt die Löschung wiederholbar

#### Scenario: Zurückgenommene Änderung nach gescheitertem Export
- **GIVEN** eine exportierte Einheit, deren geänderte Fassung Apple Health beim gescheiterten Export schon mit höherer Version erhalten haben kann
- **WHEN** der Nutzer die Änderung zurücknimmt
- **THEN** exportiert die App die Einheit mit einer Version über der versuchten, damit Apple Health die zurückgenommenen Inhalte erhält statt „schon vorhanden“ zu melden

#### Scenario: Importierte Einheit
- **GIVEN** eine aus Apple Health importierte Einheit (Quelle `healthKit`)
- **WHEN** ein automatischer Lauf stattfindet
- **THEN** exportiert die App sie nicht

#### Scenario: Exportfehler beim Beenden
- **GIVEN** Apple Health meldet beim automatischen Export einen Fehler
- **WHEN** der Nutzer eine Cardio-Einheit beendet
- **THEN** ist die Einheit gespeichert und die Detailansicht zeigt den fehlgeschlagenen Export mit Wiederholungsmöglichkeit

#### Scenario: Nachgetragene Einheit
- **GIVEN** eine über den Assistenten nachgetragene Einheit (Quelle `manual`) und der Schalter ist an
- **WHEN** ein automatischer Lauf stattfindet
- **THEN** exportiert die App sie nicht, und die Detailansicht bietet weiter „In Apple Health sichern“ an
