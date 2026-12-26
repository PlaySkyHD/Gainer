## ADDED Requirements

### Requirement: Körpermaße erfassen

Der Nutzer SHALL Taille, Hüfte, Brust sowie Oberarm und Oberschenkel je links und rechts in cm mit höchstens einer Nachkommastelle erfassen können, je Tag, einzeln und ohne Check-in. Ein nicht gemessenes Maß MUST leer bleiben und MUST NOT als 0 erscheinen. App und Server MUST dieselben Grenzen einschließlich prüfen: Taille, Hüfte und Brust 40–250 cm, Oberarm 10–100 cm, Oberschenkel 20–150 cm.

#### Scenario: Ein einzelnes Maß ohne Check-in
- **GIVEN** für heute gibt es keinen Check-in
- **WHEN** der Nutzer nur die Taille mit 82,5 cm sichert
- **THEN** ist die Messung gespeichert, die übrigen Maße sind leer und es entsteht kein Check-in

#### Scenario: Grenzen
- **GIVEN** das Formular ist offen
- **WHEN** der Nutzer für die Taille 39,9 oder 82,55 einträgt und sichert
- **THEN** steht am Feld „Zwischen 40 und 250 cm, höchstens eine Nachkommastelle.“ und nichts wird gespeichert
- **AND** 40 und 250 cm werden angenommen

#### Scenario: Nutzerisolation
- **GIVEN** zwei Nutzer haben am selben Tag gemessen
- **WHEN** einer seine Messungen liest oder ändert
- **THEN** sieht und ändert er nur seine eigenen

### Requirement: Formular für Körpermaße

Das Sheet „Maße“ SHALL den Tag über die Datums-Chips wählen und zukünftige Tage sperren. Platzhalter ist der letzte frühere Wert je Maß. „Sichern“ MUST gesperrt sein, solange kein Maß eingetragen ist. Beim Datumswechsel MUST ausgefüllte bearbeitete Felder bleiben, alle anderen, auch geleerte, zeigen den neuen Tag. Gespeichert werden nur bearbeitete Felder. Schließen mit ungesicherter Eingabe MUST nachfragen; ein ungültiges Maß MUST ins Bild kommen und angesagt werden.

#### Scenario: Datum nach der Eingabe ändern
- **GIVEN** der Nutzer hat 82,5 cm Taille eingetragen und für gestern ist eine Hüfte von 98 cm gespeichert
- **WHEN** er „Gestern“ wählt und sichert
- **THEN** hat gestern Taille 82,5 cm und Hüfte 98 cm

#### Scenario: Hin und zurück mit gleichem Wert
- **GIVEN** für gestern ist die Taille mit 82,5 cm gespeichert und der Nutzer trägt für heute ebenfalls 82,5 cm ein
- **WHEN** er „Gestern“ und danach wieder „Heute“ wählt
- **THEN** steht 82,5 weiter im Feld Taille

#### Scenario: Eingabe zurückgenommen
- **GIVEN** für gestern ist die Taille mit 82,5 cm gespeichert, und der Nutzer hat für heute eine Taille getippt und wieder geleert
- **WHEN** er „Gestern“ wählt, die Brust einträgt und sichert
- **THEN** zeigt das Feld Taille 82,5, und der Wert bleibt gespeichert

#### Scenario: Mitgenommene Eingabe geleert
- **GIVEN** für gestern ist die Taille mit 90 cm gespeichert, und der Nutzer hat für heute 82 cm eingetragen
- **WHEN** er „Gestern“ wählt, das Feld Taille leert, die Brust einträgt und sichert
- **THEN** zeigt das leere Feld 90 als Platzhalter, und die 90 cm bleiben gespeichert

#### Scenario: Fehler außerhalb des Bilds
- **GIVEN** ein ungültiger Wert für die Taille und das Formular ist bis zum Oberschenkel gescrollt
- **WHEN** der Nutzer sichert
- **THEN** scrollt das Formular zur Taille, und VoiceOver nennt Maß und Grenzen

#### Scenario: Wert leeren
- **GIVEN** eine Messung mit Taille und Hüfte
- **WHEN** der Nutzer das Feld Hüfte leert und sichert
- **THEN** bleibt die Taille, und die Hüfte dieses Tages ist leer

#### Scenario: Platzhalter wird nicht gespeichert
- **GIVEN** die letzte Brustmessung war 101 cm
- **WHEN** der Nutzer nur die Taille einträgt und sichert
- **THEN** bleibt die Brust dieses Tages leer

### Requirement: Seite Körpermaße

Der Check-in-Tab SHALL nach dem Körperziel die Gruppe „Fortschritt“ mit der Zeile „Körpermaße“ zeigen. Die Seite SHALL je gemessenem Maß den letzten Wert und die Veränderung zur vorherigen Messung desselben Maßes nennen, ohne Bewertung durch Farbe, und darunter alle Messungen, neueste zuerst. Antippen öffnet das Formular des Tages; Wischen und langes Drücken löschen die Messung nach Rückfrage, auch als VoiceOver-Aktion. Tage ohne Werte MUST NOT erscheinen.

#### Scenario: Veränderung zur vorherigen Messung
- **GIVEN** Taille 84 cm am 12. Oktober, eine Messung nur der Hüfte im November und Taille 82,5 cm am 12. Dezember
- **WHEN** der Nutzer die Seite öffnet
- **THEN** steht bei Taille „82,5 cm“ und „−1,5 cm seit 12. Okt.“

#### Scenario: Erste Messung
- **GIVEN** die Brust wurde einmal gemessen
- **WHEN** der Nutzer die Seite öffnet
- **THEN** nennt die Zeile den Wert und das Datum der Messung, aber keine Veränderung

#### Scenario: Messung löschen
- **GIVEN** zwei Messungen
- **WHEN** der Nutzer die neuere löscht und bestätigt
- **THEN** verschwindet sie, „Aktuell“ zeigt die ältere, und nach dem Sync fehlt sie auf allen Geräten

#### Scenario: Noch keine Messung
- **GIVEN** es gibt keine Messung
- **WHEN** der Nutzer die Seite öffnet
- **THEN** nennt sie Nutzen und Speicherort und bietet „Maße eintragen“ an

### Requirement: Verlauf eines Körpermaßes

Antippen eines Maßes SHALL seinen Verlauf als Liniendiagramm über „3 Monate“, „1 Jahr“ (Standard) oder „Alles“ öffnen, darunter Zeitraum, Veränderung vom ersten zum letzten Wert des Zeitraums und die einzelnen Werte. Die x-Achse MUST die Zeitabstände wiedergeben. VoiceOver MUST Anzahl, ersten und letzten Wert statt der Grafik nennen.

#### Scenario: Veränderung im Zeitraum
- **GIVEN** Taille 86 cm im Januar, 84 cm im Oktober und 82,5 cm im Dezember
- **WHEN** der Nutzer „1 Jahr“ und danach „3 Monate“ wählt
- **THEN** steht erst „−3,5 cm im Zeitraum“ und danach „−1,5 cm im Zeitraum“

#### Scenario: Ein Wert oder keiner
- **GIVEN** im gewählten Zeitraum liegt nur ein Wert
- **WHEN** der Verlauf erscheint
- **THEN** zeigt er den Punkt ohne Veränderung
- **AND** ohne Wert im Zeitraum steht „Keine Messung in diesem Zeitraum.“

### Requirement: Körpermaße auf dem Server

Der Server SHALL je Nutzer und lokalem Datum höchstens eine Messung mit Version speichern. Der Export der eigenen Daten MUST sie enthalten, die Kontolöschung MUST sie entfernen. Körpermaße MUST NOT in Teilen-Links, KI-Anfragen, Kalorienrechner, Trainingsempfehlungen oder Logs eingehen.

#### Scenario: Export und Löschung
- **GIVEN** ein Nutzer hat eine Messung mehrfach geändert
- **WHEN** er exportiert und sein Konto danach gelöscht wird
- **THEN** enthält der Export die neueste Fassung genau einmal, und nach der Löschung gibt es keine seiner Messungen mehr
