## MODIFIED Requirements

### Requirement: Export nach Apple Health

Der Nutzer SHALL eine beendete Cardio-Einheit nach Apple Health sichern können, von Hand oder automatisch: als Workout ihrer Sportart (Rad-Ergometer als Radfahren, Ski-Ergometer als Skilanglauf, Stepper als Treppensteigen) mit Pulsproben und, falls vorhanden, Distanz und kcal. Indoor-Arten MUST als Indoor-Workout markiert sein. Ein erneuter Export derselben Inhalte MUST ohne Dublette mit „bereits vorhanden“ enden. Ohne Schreibrecht MUST die App den Grund zeigen.

#### Scenario: Erster Export
- **GIVEN** eine beendete Rad-Ergometer-Einheit mit 360 Pulswerten
- **WHEN** der Nutzer „In Apple Health sichern“ tippt und erlaubt
- **THEN** enthält Apple Health ein Indoor-Radtraining mit Pulsproben und die Detailansicht zeigt „In Apple Health gesichert“

#### Scenario: Laufeinheit exportieren
- **GIVEN** eine beendete Laufeinheit mit 5,2 km
- **WHEN** der Nutzer sie nach Apple Health sichert
- **THEN** enthält Apple Health ein Lauftraining ohne Indoor-Markierung mit 5,2 km und Pulsproben

#### Scenario: Doppelt tippen
- **GIVEN** eine bereits exportierte Einheit
- **WHEN** der Export erneut läuft
- **THEN** entsteht kein zweites Workout

## ADDED Requirements

### Requirement: Cardio automatisch in Apple Health sichern

Mit „Trainings automatisch sichern“ (standardmäßig an) MUST die App eigene beendete Cardio-Einheiten nach dem Speichern ohne Nutzeraktion exportieren, geänderte Export-Inhalte mit höherer Version ersetzen, ohne Puls, Distanz oder Energie doppelt zu hinterlassen, und gelöschte exportierte Einheiten in Apple Health löschen. Aus Apple Health importierte Einheiten MUST NOT exportiert werden. Fehler DÜRFEN Beenden und Speichern nicht abbrechen.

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
