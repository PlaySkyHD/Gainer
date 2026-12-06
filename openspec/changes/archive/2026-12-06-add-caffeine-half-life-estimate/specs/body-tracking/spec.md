## ADDED Requirements

### Requirement: Halbwertszeit schätzen

Die App SHALL im Sheet „Halbwertszeit“ eine Taste „Schätzen“ anbieten, die mit den Fragen Rauchen und Pille (Ja/Nein, ohne Vorauswahl) eine Halbwertszeit schätzt: 5 h × 0,65 bei Rauchen × 1,5 bei Pille, auf 0,5 h gerundet (x,25 und x,75 aufwärts), begrenzt auf 1,5–10 h. Das Ergebnis MUST immer mit dem Hinweis erscheinen, dass es eine Schätzung ohne medizinische Aussage ist; die Quellen MUST erreichbar sein.

#### Scenario: Vier Fälle
- **WHEN** der Nutzer nein/nein, nur Rauchen, nur Pille oder beides wählt
- **THEN** zeigt das Sheet 5, 3,5, 7,5 bzw. 5 Stunden mit dem Hinweis

### Requirement: Geschätzte Halbwertszeit übernehmen

„Übernehmen“ im Assistenten SHALL erst mit beiden Antworten aktiv sein und nur die Halbwertszeit wie eine manuelle Änderung speichern. Die Antworten MUST NOT gespeichert oder gesendet werden; „Abbrechen“ und Wischen MUST nichts ändern.

#### Scenario: Übernehmen erst mit beiden Antworten
- **GIVEN** nur die Frage zum Rauchen ist beantwortet
- **THEN** zeigt das Sheet kein Ergebnis und „Übernehmen“ ist deaktiviert

#### Scenario: Übernehmen speichert nur die Halbwertszeit
- **GIVEN** die gespeicherte Halbwertszeit ist 5 h
- **WHEN** der Nutzer Rauchen „Ja“, Pille „Nein“ wählt und „Übernehmen“ tippt
- **THEN** zeigt der −/+-Wert 3,5 h, das Profil speichert und synchronisiert nur die Halbwertszeit 3,5 h, und beim erneuten Öffnen des Assistenten sind beide Fragen unbeantwortet

#### Scenario: Gleicher Wert
- **GIVEN** die wirksame Halbwertszeit ist 5 h
- **WHEN** der Nutzer nein/nein wählt und „Übernehmen“ tippt
- **THEN** schließt das Sheet, ohne das Profil zu ändern

#### Scenario: Abbrechen
- **WHEN** der Nutzer nach beiden Antworten „Abbrechen“ tippt oder das Sheet wegwischt
- **THEN** bleiben Profil und −/+-Wert unverändert
