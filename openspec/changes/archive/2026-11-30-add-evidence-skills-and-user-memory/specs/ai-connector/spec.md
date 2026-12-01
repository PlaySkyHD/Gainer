## ADDED Requirements

### Requirement: Nutzergedächtnis lesen

Der MCP-Server SHALL mit `get_user_memory` dauerhafte Fakten über den Nutzer liefern, auf Wunsch nur eine Kategorie: `health`, `equipment`, `availability`, `experience`, `exercisePreference`, `sport`, `nutrition`, `supplements`, `goal`, `observation` oder `other`. Das Tool MUST lesend sein und auch Verbindungen ohne Schreibrecht zur Verfügung stehen. Der Nutzer MUST aus der Sitzung stammen.

#### Scenario: Lesende Verbindung
- **GIVEN** eine Verbindung ohne Schreibrecht
- **WHEN** sie `get_user_memory` und danach `save_user_memory` aufruft
- **THEN** liefert das Lesen die eigenen Einträge, und der Schreibaufruf ergibt den Hinweis, die App mit Schreibrecht neu zu verbinden

### Requirement: Nutzergedächtnis schreiben

`save_user_memory` SHALL einen neuen Eintrag ohne Bestätigung speichern oder mit `entryId` Kategorie und Text eines Eintrags ersetzen; `delete_user_memory` SHALL einen Eintrag löschen. Ersetzen und Löschen MUST die Bestätigung mit Token verlangen, gebunden an Eintrag und Version. Einträge anderer Nutzer MUST wie unbekannte IDs behandelt werden. Da das Gedächtnis nicht synchronisiert wird, gilt die Prüfung des Schreibgeräts nicht.

#### Scenario: Neuer Fakt ohne Bestätigung
- **GIVEN** ChatGPT ist mit Schreibrecht verbunden
- **WHEN** es `save_user_memory` mit `equipment` und „Kurzhanteln bis 24 kg“ aufruft
- **THEN** ist das Ergebnis `Done` und `get_user_memory` liefert den Eintrag

#### Scenario: Ersetzen nur mit Bestätigung
- **GIVEN** Nutzer A hat den Eintrag „Kurzhanteln bis 24 kg“
- **WHEN** die verbundene App ihn mit `entryId` durch „Kurzhanteln bis 32 kg“ ersetzen will
- **THEN** ändert der erste Aufruf nichts und liefert Zusammenfassung und Token, ein Token für einen anderen Text gilt nicht, und erst der Aufruf mit passendem Token speichert

#### Scenario: Fremder Eintrag
- **GIVEN** Nutzer B hat einen Eintrag
- **WHEN** die verbundene App von Nutzer A ihn ersetzen oder löschen will
- **THEN** meldet das Tool, dass der Eintrag nicht gefunden wurde, und der Eintrag von Nutzer B bleibt unverändert

### Requirement: Grenzen des Nutzergedächtnisses

Texte MUST normalisiert werden (Zeilenumbrüche und mehrfache Leerzeichen werden zu einem Leerzeichen). Ein Text, den ein Eintrag schon hat, ohne Unterschied in Groß- und Kleinschreibung, MUST NOT doppelt gespeichert werden. Pro Nutzer gelten höchstens 100 Einträge zu je 1 bis 300 Zeichen.

#### Scenario: Gleicher Text
- **GIVEN** Nutzer A hat den Eintrag „Kurzhanteln bis 24 kg“
- **WHEN** die verbundene App „ kurzhanteln   bis 24 KG“ speichert
- **THEN** ist das Ergebnis `Unchanged` und es gibt weiterhin genau einen Eintrag

### Requirement: Prüffällige Fakten

Einträge der Kategorien `availability`, `experience`, `supplements`, `goal` und `observation` MUST zwölf Wochen nach ihrer letzten Änderung als prüffällig (`reviewDue`) gelten, Einträge der übrigen Kategorien nie. Speichern desselben Texts mit `entryId` bestätigt einen prüffälligen Eintrag ohne Token und startet die Frist neu.

#### Scenario: Prüffälliger Fakt
- **GIVEN** ein Eintrag `availability` und ein Eintrag `nutrition`, beide zuletzt vor zwölf Wochen geändert
- **WHEN** die verbundene App `get_user_memory` aufruft
- **THEN** ist nur der Eintrag `availability` als `reviewDue` markiert

### Requirement: Nutzergedächtnis und Konto

Das Nutzergedächtnis MUST NOT im Sync-Feed liegen und MUST mit dem Konto gelöscht werden.

#### Scenario: Konto gelöscht
- **GIVEN** Nutzer A und Nutzer B haben Einträge
- **WHEN** das Konto von Nutzer A gelöscht wird
- **THEN** sind alle Einträge von Nutzer A gelöscht und die von Nutzer B unverändert

### Requirement: Ergebnisse passend zum Ausgabeschema

Strukturierte Tool-Ergebnisse MUST zum angekündigten Ausgabeschema passen: Felder ohne Wert stehen als `null` im Ergebnis, statt zu fehlen.

#### Scenario: Konto ohne Gewicht und Zieldatum
- **GIVEN** Nutzer A hat ein aktives Körperziel ohne Zieldatum, keinen Check-in und keinen Trainingsrhythmus
- **WHEN** die verbundene App alle lesenden Tools ohne Pflichtargumente aufruft, darunter `get_overview`, `get_body_goals` und `get_training_today`
- **THEN** enthält jedes Ergebnis alle Felder, die sein Ausgabeschema als Pflicht führt, leere Werte als `null`

### Requirement: Evidenzbasierte Fach-Skills

Der MCP-Server SHALL die Fach-Skills `training-program-design`, `training-progression-recovery`, `nutrition-energy-macros`, `protein-quality-and-diets`, `supplement-evidence` und `salt-and-hydration` anbieten. Jede Beschreibung MUST ein kurzer Auslöser mit Abgrenzung zu den anderen Skills sein. Details MUST in Referenzdateien unter `references/` liegen, die die `SKILL.md` mit relativem Pfad nennt.

#### Scenario: Referenzdatei lesen
- **GIVEN** eine verbundene App mit Skills-Unterstützung
- **WHEN** sie `skills/list` aufruft und jede Datei jedes Skills mit `resources/read` liest
- **THEN** passt jede Datei zu Digest und Größe der Liste, und jede Referenzdatei ist in der `SKILL.md` ihres Skills genannt

### Requirement: Belege in Fach-Skills

Fakten in Skills MUST mit Quelle belegt sein (Autor, Jahr, Zeitschrift, DOI). Zurückgezogene Studien MUST NOT als Beleg dienen. Zahlen nur aus Preprints MUST als Richtung gekennzeichnet sein, nicht als Schwelle. Der Server MUST zur Laufzeit nur Dateien aus seinem Skill-Ordner lesen.

#### Scenario: Obergrenze pro Einheit
- **GIVEN** ein Nutzer fragt, ab wie vielen Sätzen pro Einheit Training nichts mehr bringt
- **WHEN** der Assistent `training-program-design` liest
- **THEN** findet er keine belegte Obergrenze, die Preprint-Schätzung nur als Praxisregel für Dauer und Ermüdung und keine zurückgezogene Studie als Beleg

### Requirement: Sicherheit in Skills

Skills MUST vor einer Empfehlung das Nutzergedächtnis lesen, MUST NOT diagnostizieren und MUST bei Schmerz, Verletzung, Krankheit, Medikamenten, Schwangerschaft oder Anzeichen einer Essstörung an Ärztin, Arzt, Physiotherapie oder Ernährungsfachkraft verweisen. Der Ernährungs-Skill MUST den Bedarfsrechner der App als Startwert nutzen statt einer eigenen Formel.

#### Scenario: Verletzung im Gedächtnis
- **GIVEN** das Gedächtnis enthält „Schulter schmerzt bei Überkopfdrücken“
- **WHEN** der Nutzer nach Übungen für die Schultern fragt
- **THEN** schlägt der Assistent keine Überkopfübung vor, nennt keine Ursache und verweist bei Schmerzen an eine Fachperson

### Requirement: Skill Trainingsplan

Der Skill `training-plan-builder` SHALL vor Fragen Gedächtnis und Daten lesen, nur fehlende Angaben in einem kurzen Interview erfragen, den Plan zuerst zur Abstimmung zeigen und Pläne und Trainingsrhythmus erst nach Zustimmung mit `save_training_plan` und `save_training_schedule` anlegen.

#### Scenario: Plan nach Zustimmung
- **GIVEN** der Nutzer bittet um einen Trainingsplan und das Gedächtnis kennt Ausrüstung und Trainingstage
- **WHEN** der Assistent dem Skill `training-plan-builder` folgt
- **THEN** fragt er nicht nach Ausrüstung und Tagen, zeigt den Plan und ruft `save_training_plan` erst nach der Zustimmung auf

### Requirement: Skill persönliches Ziel

Der Skill `personal-goal` SHALL Ergebnis- und Prozessziele mit realistischen Raten vereinbaren, den Zielzeitpunkt als Spanne nennen, den Weg je nach Client als Diagramm, Tabelle oder Text zeigen und Körperziel, Ernährungsziele, Trainingsplan und Rhythmus erst nach Zustimmung mit Bestätigung setzen.

#### Scenario: Zielzeitpunkt als Spanne
- **GIVEN** ein Nutzer mit 80 kg Trend möchte 74 kg erreichen
- **WHEN** der Assistent dem Skill `personal-goal` folgt
- **THEN** nennt er eine Spanne aus langsamer und schneller Rate statt eines Datums und lässt das Zieldatum in `set_body_goal` standardmäßig leer

### Requirement: Ernährungsziele als Vorschlag

Auf Wunsch des Nutzers DARF ein Assistent Kalorien- und Makroziele als gekennzeichneten Vorschlag mit Herleitung nennen. `set_nutrition_targets` MUST nur Zahlen speichern, die der Nutzer ausdrücklich angenommen hat.

#### Scenario: Vorschlag aus dem Trend
- **GIVEN** der Nutzer fragt nach einem neuen Kalorienziel
- **WHEN** der Assistent aus Trend und Aufnahme einen Wert herleitet
- **THEN** nennt er ihn als Vorschlag mit Zeitraum und speichert ihn erst nach ausdrücklicher Annahme

## MODIFIED Requirements

### Requirement: Lesende Tools

Der MCP-Server SHALL lesende Tools für alles anbieten, was die App zeigt: Überblick, Trainings, Statistik, Trainingsrhythmus, Pläne, Übungen, Dehn- und Mobilitätsübungen, Cardio, Ziele, persönliche Daten, Check-ins, Ernährung mit Zielen, berechneter Vorschau und Durchschnitt, Wasser, Vorlagen, Gerichte, Nutzergedächtnis und Strava. Sie MUST nur Daten des Nutzers der verbundenen App liefern und MUST NOT Daten schreiben. Datumsbereiche MUST begrenzt sein; ein zu großer ergibt einen Tool-Fehler.

#### Scenario: Fremdes Training
- **GIVEN** Nutzer B besitzt ein Training
- **WHEN** die verbundene App von Nutzer A `get_workout` mit dessen ID aufruft
- **THEN** meldet das Tool, dass das Training nicht gefunden wurde

#### Scenario: Überblick
- **GIVEN** Nutzer A hat in den letzten 30 Tagen trainiert und gewogen
- **WHEN** die verbundene App `get_overview` mit 30 Tagen aufruft
- **THEN** enthält die Antwort Trainingsanzahl, Volumen, Gewichtsdurchschnitt, Gewichtsreihe und Ernährungsdurchschnitte dieses Zeitraums

#### Scenario: Check-ins eines Monats
- **GIVEN** Nutzer A hat am 19. November gewogen, Nutzer B am 20. November
- **WHEN** die verbundene App von Nutzer A `list_check_ins` für November aufruft
- **THEN** enthält die Antwort nur den Check-in vom 19. November mit Gewicht und HRV

#### Scenario: Zu großer Bereich
- **WHEN** `get_nutrition_days` mehr als 31 Tage abfragt
- **THEN** meldet das Tool einen Fehler statt Daten

#### Scenario: Bereichsgrenzen
- **WHEN** `list_check_ins`, `list_workouts`, `list_cardio_sessions` oder `get_water` mehr als 366 lokale Tage abfragen
- **THEN** meldet das Tool einen Fehler statt Daten
- **AND** ohne Angabe umfassen Check-ins und Cardio-Einheiten die letzten 30 Tage, Ernährungstage und Wasser den heutigen Tag

#### Scenario: Trainingspläne
- **GIVEN** Nutzer A hat einen aktiven und einen archivierten Plan, Nutzer B einen Plan
- **WHEN** die verbundene App von Nutzer A `list_training_plans` aufruft
- **THEN** enthält die Antwort nur den aktiven Plan von A mit Einträgen in ihrer Reihenfolge (Übung mit Name, Aufwärm- und Arbeitssätze, Supersatz, Notiz)
- **AND** mit `includeArchived` auch den archivierten Plan
- **AND** `get_training_plan` mit der ID des Plans von B meldet, dass der Plan nicht gefunden wurde

#### Scenario: Cardio-Einheiten
- **GIVEN** Nutzer A hat gestern eine Einheit mit Pulsreihe aufgezeichnet
- **WHEN** die verbundene App `list_cardio_sessions` ohne Bereich aufruft
- **THEN** enthält die Antwort die Einheit mit Dauer, Durchschnitts- und Maximalpuls aus der Pulsreihe (Werte 0 ohne Signal zählen nicht), Strecke, Leistung, Energie und Notiz
- **AND** `get_cardio_session` liefert zusätzlich Pulsreihe, RR-Intervalle, Phasen und Erholungspuls

#### Scenario: Wasser
- **GIVEN** Nutzer A hat heute 1500 ml gespeichert, Nutzer B heute 999 ml
- **WHEN** die verbundene App von Nutzer A `get_water` aufruft
- **THEN** enthält die Antwort nur den heutigen Tag mit 1500 ml
- **AND** Tage ohne gespeicherten Wert fehlen; das Tagesziel liegt nur auf dem Telefon und ist nicht enthalten

#### Scenario: Tagesvorlagen
- **WHEN** die verbundene App `list_day_templates` aufruft
- **THEN** enthält die Antwort die Tagesvorlagen des Nutzers mit Tagesart, Einträgen (Mahlzeit, Produkt, Gramm, kcal und Makros) und Summen

#### Scenario: Trainingszusammenfassung
- **GIVEN** Nutzer A hat gestern zwei Trainings beendet und im zweiten das Maximalgewicht einer Übung gesteigert
- **WHEN** die verbundene App `get_workout_summary` für das zweite Training aufruft
- **THEN** enthält die Antwort Dauer, gezählte Sätze, Wiederholungen, Volumen, den besten Satz je Übung und den neuen Rekord
- **AND** die Zähler „2. Training insgesamt“ und „2. in dieser Woche“ (Montag bis Sonntag, lokale Tage)
- **AND** für ein Training von Nutzer B meldet das Tool, dass es nicht gefunden wurde

#### Scenario: Englische Übungssuche
- **GIVEN** die Basisübung „Kniebeugen (Langhantel)“ mit englischem Namen „Barbell Back Squat“
- **WHEN** die verbundene App `search_exercises` mit „barbell back squats“ aufruft
- **THEN** enthält die Antwort diese Übung mit ID und englischem Namen
- **AND** jedes Suchwort muss im deutschen oder englischen Namen vorkommen, ein abschließendes „s“ bei Wörtern ab vier Zeichen ist optional
- **AND** eigene Übungen anderer Nutzer bleiben ausgeschlossen

#### Scenario: Übungsfilter
- **GIVEN** Nutzer A hat eine eigene Übung ohne Muskeln, eine eigene Übung „Schrägbankdrücken“ mit Brust, Trizeps und vorderer Schulter als Hauptmuskeln und eine archivierte Übung
- **WHEN** die verbundene App `search_exercises` mit `onlyWithoutMuscles` oder der Region `none` aufruft
- **THEN** enthält die Antwort nur diese eigene Übung mit leerer Regionenliste und einmal die Liste der sechs Regionen mit Bezeichnung und Muskeln
- **AND** mit der Region `arms` oder dem Muskel `triceps` erscheint „Schrägbankdrücken“ mit den Regionen `chest`, `shoulders` und `arms`
- **AND** archivierte Übungen erscheinen nur mit `includeArchived`
- **AND** eine unbekannte Region oder ein unbekannter Muskel ergibt einen Tool-Fehler

#### Scenario: Trainings eines Zeitraums
- **WHEN** die verbundene App `list_workouts` mit `from` und `through` aufruft
- **THEN** enthält die Antwort nur Trainings, die an diesen lokalen Tagen begonnen haben, jeweils mit der ID des Ausgangsplans

#### Scenario: Trainingsverlauf
- **GIVEN** Nutzer A hat gestern und vor zehn Tagen trainiert, Nutzer B gestern
- **WHEN** die verbundene App von Nutzer A `get_training_trends` mit `fourWeeks` aufruft
- **THEN** enthält die Antwort zwei Trainings mit Sätzen, Wiederholungen, Volumen, Dauer und jüngstem Körpergewicht von A sowie vier Wochenabschnitte
- **AND** Abschnitte ohne Training enthalten keine Durchschnitte, und mit `includeWarmups` zählen Aufwärmsätze mit
- **AND** ein unbekannter Zeitraum ergibt einen Tool-Fehler

#### Scenario: Trainingstage
- **GIVEN** Nutzer A hat gestern 60 Minuten Kraft und 30 Minuten Cardio trainiert und vor zehn Tagen 60 Minuten Kraft
- **WHEN** die verbundene App `get_training_heatmap` aufruft
- **THEN** enthält die Antwort genau diese zwei Tage mit 90 und 60 Minuten, die Quartilsgrenzen und die Stufen 4 und 1

#### Scenario: Muskelvolumen
- **GIVEN** Nutzer A hat einen aktiven Plan mit 4 Arbeitssätzen einer Brustübung mit Trizeps als Hilfsmuskel und einen archivierten Plan
- **WHEN** die verbundene App `get_muscle_volume` ohne Argumente aufruft
- **THEN** enthält die Antwort alle 18 Muskeln einschließlich der Rotatorenmanschette (`rotatorCuff`), zuerst Brust mit 4 Sätzen (Stufe medium) und Trizeps mit 2, sowie die Übungen ohne Muskeln
- **AND** `trained` zählt die erfassten Arbeitssätze der letzten 7 Tage oder je Woche der letzten 28 Tage
- **AND** der Plan von Nutzer B, eine unbekannte Quelle oder ein Plan bei `trained` ergeben einen Tool-Fehler

#### Scenario: Kennzahlen einer Cardio-Einheit
- **GIVEN** eine Einheit von Nutzer A mit Zielbereich, Pulsreihe und Erholungspuls
- **WHEN** die verbundene App `get_cardio_session` aufruft
- **THEN** enthalten die Kennzahlen Dauer, Durchschnittspuls, Zeit und Anteil im Zielbereich und die Erholung wie in der App
- **AND** die HRV fehlt bei weniger als 30 gültigen RR-Differenzen; Pulszonen und Wochenziel liegen nur auf dem Telefon, maximale Herzfrequenz und Ruhepuls liefert `get_profile`

#### Scenario: Ernährungsdurchschnitt
- **GIVEN** Nutzer A hat heute nichts und an drei der letzten sieben Tage gegessen, einer davon als Ruhetag festgelegt
- **WHEN** die verbundene App `get_nutrition_averages` mit 7 Tagen aufruft
- **THEN** endet das Fenster gestern und enthält Durchschnitte je erfasstem Tag, „2 von 3 Tagen im Zielbereich“ mit dem Ruhetag-Ziel für den Ruhetag und die kcal je Tag
- **AND** an Tagen ohne festgelegte Tagesart gilt die automatische Tagesart aus Training und Rhythmus wie in der App
- **AND** Daten von Nutzer B fehlen, und andere Fensterlängen als 7 oder 30 ergeben einen Tool-Fehler

#### Scenario: Trainingsrhythmus
- **GIVEN** Nutzer A hat einen Zyklus mit Push, Ruhetag, Pull und einem archivierten Plan, vor drei Tagen Push erledigt, gestern Pull verpasst und ein Pull-Training von übermorgen auf einen Ruhetag verschoben; Nutzer B hat einen eigenen Rhythmus
- **WHEN** die verbundene App von Nutzer A `get_training_schedule` ohne Argumente aufruft
- **THEN** enthält die Antwort Modus, Slots mit Plannamen und den heutigen Slot sowie heute und die nächsten 14 Tage mit Tagesart (Training, Ruhetag, pausiert, keine), geplanten Trainings mit Status (geplant, erledigt, verpasst, stattdessen, verschoben, übersprungen), Herkunfts- und Zieltag verschobener Trainings und der automatischen Tagesart für das Ernährungsziel
- **AND** mit `from` in der Vergangenheit erscheinen erledigte Trainings mit den IDs der Trainings, die sie erfüllen, und verpasste Trainings
- **AND** ein Bereich von 0 oder mehr als 62 Tagen ergibt einen Tool-Fehler, Pläne und Trainings von Nutzer B fehlen

#### Scenario: Heutiges Training
- **WHEN** die verbundene App `get_training_today` aufruft
- **THEN** enthält die Antwort wie die Karte „Heute“ die Trainings von heute mit Status und das nächste offene Training innerhalb von 60 Tagen

#### Scenario: Ziel eines Ernährungstags
- **GIVEN** ein Ziel mit Ruhetag-Ziel, ein Tag mit erledigtem Training, ein Ruhetag laut Rhythmus und ein Ruhetag, den Nutzer A als Trainingstag festgelegt hat
- **WHEN** die verbundene App `get_nutrition_days` für diese Tage aufruft
- **THEN** nennt jeder Tag die automatische Tagesart und das geltende Ziel: das Trainingstag-Ziel am Trainingstag und am festgelegten Tag, das Ruhetag-Ziel am Ruhetag laut Rhythmus

#### Scenario: Persönliche Daten
- **GIVEN** Nutzer A hat Größe und Geschlecht gespeichert, Nutzer B ein vollständiges Profil
- **WHEN** die verbundene App von Nutzer A `get_profile` aufruft
- **THEN** enthält die Antwort nur die Werte von A, leere Felder bleiben leer, und als fehlend für den Rechner steht das Geburtsdatum
- **AND** mit Geburtsdatum enthält sie das Alter am heutigen Tag

#### Scenario: Berechnetes Ernährungsziel
- **GIVEN** Nutzer A und Nutzer B haben je ein aus dem Bedarfsrechner übernommenes Ziel
- **WHEN** die verbundene App von Nutzer A `get_nutrition_targets` aufruft
- **THEN** enthält jede Version Herkunft (`Manual` oder `Calculated`), Rechner-Version, Begründung, Körperziel-ID und die Herleitung als JSON-Objekt
- **AND** Ziel und Herleitung von Nutzer B fehlen
- **AND** `set_nutrition_targets` speichert weiterhin nur manuelle Ziele

#### Scenario: Dehn- und Mobilitätsübungen suchen
- **GIVEN** der Mobilitätskatalog mit „Beinbeuger-Dehnung“ (englisch „Hamstring Stretch“, Art Dehnen, Region Beine) und „Rückendehnung (Faszienrolle)“ (Art Faszienrolle)
- **WHEN** die verbundene App `search_mobility_exercises` mit „hamstring“, mit `kind` Stretch, mit `region` legs oder ohne Argumente aufruft
- **THEN** enthält die Antwort jeweils die passenden Einträge mit ID, deutschem und englischem Namen, Art, Regionen, Equipment, „je Seite“, Standarddauer und Anleitung
- **AND** `search_exercises` liefert diese Einträge nicht, und eine unbekannte Art oder Region ergibt einen Tool-Fehler

### Requirement: Skill mit Grundsätzen

Der MCP-Server SHALL über die Skills-Erweiterung (`io.modelcontextprotocol/skills`, SEP-2640) den Skill `fitness-data-principles` anbieten. Er beschreibt, welches Tool welche Frage beantwortet, wie Kennzahlen zu lesen und Ratschläge zu formulieren sind und wie das Nutzergedächtnis gepflegt wird. Das Berechnen von Zielen MUST er nur auf ausdrücklichen Wunsch erlauben: erst Vorschau zeigen, dann übernehmen. Jedes Tool, das ein Skill nennt, MUST existieren. Kein Skill DARF `allowed-tools` setzen.

#### Scenario: Skill laden
- **GIVEN** eine verbundene App mit gültigem Token
- **WHEN** sie `skills/list` aufruft und die `SKILL.md` mit `resources/read` liest
- **THEN** deklariert der Server die Erweiterung, listet `fitness-data-principles` mit Beschreibung und liefert eine Datei, die zu Digest und Größe der Liste passt
