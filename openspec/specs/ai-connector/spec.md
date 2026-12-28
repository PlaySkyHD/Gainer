# ai-connector Specification

## Purpose
Externe KI-Assistenten wie ChatGPT lesen die Daten eines Nutzers über einen MCP-Server, nachdem der Nutzer sie per OAuth und Passkey freigegeben hat. Hat der Nutzer bei der Freigabe auch das Schreiben erlaubt, tragen sie Daten für ihn ein; Ändern und Löschen bestätigt er einzeln. Der Zugriff ist auf die eigenen Daten begrenzt.

## Requirements

### Requirement: MCP-Endpunkt für KI-Assistenten

Die API SHALL unter `/api/v1/mcp` einen MCP-Server über Streamable HTTP anbieten. Er MUST nur Anfragen mit dem Token einer verbundenen App annehmen. Ohne gültiges Token MUST er 401 mit `WWW-Authenticate: Bearer resource_metadata="…"` antworten, mit dem App-Token einer Geräte-Session 403.

#### Scenario: Ohne Token
- **GIVEN** ChatGPT kennt nur die URL des MCP-Servers
- **WHEN** es `/api/v1/mcp` ohne Token aufruft
- **THEN** antwortet die API mit 401 und verweist im Header auf die Protected-Resource-Metadaten

#### Scenario: App-Token
- **GIVEN** ein Access-Token der iOS-App
- **WHEN** damit `/api/v1/mcp` aufgerufen wird
- **THEN** antwortet die API mit 403

### Requirement: Kein Clienttext aus dem MCP-Server im Log

Text, den ein Client an den MCP-Server sendet, etwa der Name eines unbekannten Werkzeugs, einer Ressource oder einer Methode, MUST NOT im Log stehen, auch nicht in einer Exception. Scheitert ein registriertes Werkzeug unerwartet, SHALL die API genau eine Fehlerzeile mit seinem Namen und der Exception schreiben. Den Text einer Ablehnung an den Assistenten MUST NOT sie loggen.

#### Scenario: Unbekannte Namen
- **GIVEN** eine verbundene App
- **WHEN** sie ein unbekanntes Werkzeug, eine unbekannte Ressource und eine unbekannte Methode aufruft
- **THEN** bekommt sie jeweils einen Fehler, und keine Logzeile enthält die gesendeten Namen

#### Scenario: Unerwarteter Fehler
- **GIVEN** die Abfrage hinter `get_water` wirft eine unerwartete Exception
- **WHEN** die verbundene App `get_water` aufruft
- **THEN** schreibt die API genau eine Fehlerzeile mit `get_water` und der Exception

#### Scenario: Ablehnung an den Assistenten
- **WHEN** `get_workout` ein Training nicht findet
- **THEN** bekommt die App den Fehlertext, und er steht nicht im Log

### Requirement: Lesende Tools

Der MCP-Server SHALL lesende Tools für alles anbieten, was die App zeigt: Überblick, Trainings, Statistik, Trainingsrhythmus, Pläne, Übungen, Dehn- und Mobilitätsübungen, Cardio, Ziele, persönliche Daten, Check-ins, Ernährung mit Zielen, Vorschau, Durchschnitt und Gesamtumsatz, Wasser, Vorlagen, Gerichte, Nutzergedächtnis und Strava. Sie MUST nur Daten des Nutzers der verbundenen App liefern und MUST NOT Daten schreiben. Datumsbereiche MUST begrenzt sein; ein zu großer ergibt einen Tool-Fehler.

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
- **THEN** enthält die Antwort nur den Check-in vom 19. November mit Gewicht, HRV, Körperfett und fettfreier Masse (nicht Muskelmasse)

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

#### Scenario: Beobachteter Gesamtumsatz
- **GIVEN** Nutzer A hat in den letzten 28 Tagen an 20 Tagen vollständig gegessen und an 20 Tagen gewogen, Nutzer B ebenfalls
- **WHEN** die verbundene App von Nutzer A `get_energy_expenditure` ohne Argumente aufruft
- **THEN** enthält die Antwort dasselbe Fenster bis gestern und dieselben Werte wie `GET /api/v1/insights/energy-expenditure` für A, einschließlich `previousWeek`
- **AND** Daten von Nutzer B fehlen, und ein Tag nach heute als `through` ergibt einen Tool-Fehler

#### Scenario: Dehnen und Mobilität eines Trainings
- **GIVEN** Nutzer A hat ein Training mit zwei Mobilitätseinträgen (60 s je Seite für eine Dehnung mit `perSide`, 30 s für eine Mobilitätsübung), Nutzer B ein Training mit einem Mobilitätseintrag
- **WHEN** die verbundene App von Nutzer A `get_workout` für sein Training aufruft
- **THEN** enthält die Antwort beide Einträge in ihrer Reihenfolge mit Katalog-ID, Name, Dauer in Sekunden und „je Seite“-Kennzeichen sowie die Gesamtdauer 150 s
- **AND** `get_workout` mit der ID des Trainings von B meldet, dass das Training nicht gefunden wurde

### Requirement: OAuth-Discovery

Die API SHALL Protected-Resource-Metadaten unter `/.well-known/oauth-protected-resource` und `/.well-known/oauth-protected-resource/api/v1/mcp` sowie Authorization-Server-Metadaten unter `/.well-known/oauth-authorization-server` ausliefern. Die Metadaten MUST `code` als Antworttyp, `authorization_code` und `refresh_token` als Grant, `S256` als einzige PKCE-Methode, `none` als Client-Authentifizierung und die Scopes `gainer:read` und `gainer:write` nennen.

#### Scenario: Discovery
- **GIVEN** ChatGPT hat einen 401 mit `resource_metadata` erhalten
- **WHEN** es die Metadaten abruft
- **THEN** findet es Autorisierungs-, Token- und Registrierungsendpunkt, die unterstützte PKCE-Methode und beide Scopes

### Requirement: Client-Registrierung

`POST /api/v1/oauth/register` SHALL öffentliche Clients ohne Speicherung registrieren. Jede Redirect-URI MUST HTTPS verwenden und auf einem erlaubten Host liegen; sonst MUST die Registrierung mit `invalid_redirect_uri` scheitern. Der Endpunkt MUST pro Client begrenzt sein.

#### Scenario: Fremder Host
- **GIVEN** eine Registrierung mit `https://attacker.example/callback`
- **WHEN** sie eintrifft
- **THEN** antwortet die API mit 400 und `invalid_redirect_uri`

### Requirement: Freigabe mit Passkey

`GET /api/v1/oauth/authorize` SHALL eine Freigabeseite zeigen, die den Empfänger nennt und per Passkey anmeldet. Fragt der Client `gainer:write` an, MUST sie Schreiben als eigenes, anfangs leeres Häkchen anbieten, sonst bleibt die Freigabe lesend. Erst nach geprüftem Passkey eines aktiven Kontos MUST ein einmaliger Code mit 60 Sekunden Laufzeit entstehen. Unbekannte `client_id` oder `redirect_uri` MUST eine Fehlerseite ohne Weiterleitung ergeben; Ablehnen leitet mit `error=access_denied` zurück.

#### Scenario: Freigabe
- **GIVEN** ChatGPT leitet mit gültigem Client, Redirect-URI, `state` und PKCE-Challenge weiter
- **WHEN** der Nutzer sich mit seinem Passkey anmeldet
- **THEN** leitet die Seite mit `code` und unverändertem `state` an die Redirect-URI zurück

#### Scenario: Unbekannte Redirect-URI
- **GIVEN** die `redirect_uri` gehört nicht zum Client
- **WHEN** die Freigabeseite aufgerufen wird
- **THEN** zeigt die API eine Fehlerseite und leitet nicht weiter

#### Scenario: Schreiben angefragt, aber nicht erlaubt
- **GIVEN** Claude fragt `gainer:read gainer:write` an
- **WHEN** der Nutzer sich mit Passkey anmeldet, ohne das Häkchen „Einträge anlegen, ändern und löschen erlauben“ zu setzen
- **THEN** nennt die Token-Antwort nur `gainer:read` und die verbundene App sieht keine Schreib-Tools

### Requirement: Token-Endpunkt

`POST /api/v1/oauth/token` SHALL einen Code mit passendem `client_id`, `redirect_uri` und `code_verifier` (S256) gegen Access- und Refresh-Token einer neuen verbundenen App tauschen und Refresh-Tokens verbundener Apps rotieren. Die Antwort MUST die gewährten Scopes nennen, und ein Refresh MUST das Schreibrecht der Session behalten. Ein zweites Einlösen, ein falscher Verifier oder das Refresh-Token einer Geräte-Session MUST mit `invalid_grant` scheitern.

#### Scenario: Code doppelt eingelöst
- **GIVEN** ein Code wurde bereits gegen Tokens getauscht
- **WHEN** er erneut eingelöst wird
- **THEN** antwortet die API mit 400 und `invalid_grant`

#### Scenario: Falscher Verifier
- **GIVEN** ein gültiger Code
- **WHEN** er mit einem nicht passenden `code_verifier` eingelöst wird
- **THEN** antwortet die API mit 400 und `invalid_grant`

#### Scenario: Schreibrecht nach Refresh
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie ihr Refresh-Token tauscht
- **THEN** nennt die Antwort `gainer:read gainer:write` und das neue Access-Token öffnet die Schreib-Tools

### Requirement: Trainingsanalyse über MCP

Der MCP-Server SHALL das lesende Tool `get_training_analysis(period, exerciseId?)` anbieten, das die Trainingsanalyse der App für 4 Wochen, 3 Monate (Standard) oder 1 Jahr liefert: Algorithmusversion, je Übung Einheiten, Trends, Status, Ermüdungssignale, Empfehlung mit Text, Bremswerten und Alternativen sowie Gründe, dazu den Gesamtteil. Die Beschreibung MUST Regeln und Schwellen samt Deload-Abrundung und Bremsen nennen und sagen, dass die Empfehlungen keine medizinische Beratung sind.

#### Scenario: Analyse des Nutzers
- **GIVEN** Nutzer A hat eine eigene Übung in drei Trainings gesteigert, zuletzt 3 × 12 bei 65 kg, Nutzer B hat eine eigene Übung trainiert
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** enthält die Antwort nur die Übung von A mit Status `Progressing`, der Empfehlung `IncreaseWeight` auf 67,5 kg ohne Alternativen und ohne Gründe

#### Scenario: Fremde Übung und unbegrenzter Zeitraum
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` mit der Übung von B oder mit dem Zeitraum `all` aufruft
- **THEN** meldet das Tool einen Fehler statt Daten

#### Scenario: Version und Schlafbremse
- **GIVEN** Nutzer A hat zuletzt 3 × 12 bei 65 kg trainiert und heute einen Check-in mit 340 Minuten Schlaf, Nutzer B hat heute 300 Minuten eingetragen
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** trägt die Antwort `training-analysis-v5`, und die Empfehlung ist `KeepWeight` mit 65 kg × 12 und `SleepMinutes` 340

#### Scenario: Erholungsbremse über MCP
- **GIVEN** Nutzer A hat zuletzt 3 × 12 bei 65 kg trainiert, und Ruhepuls 62 bpm und HRV 38 ms von heute sind beide auffällig schlechter als sein Schnitt
- **WHEN** die verbundene App von Nutzer A `get_training_analysis` aufruft
- **THEN** ist die Empfehlung `KeepWeight` mit 65 kg × 12, beiden Werten und beiden Schnitten

### Requirement: Wiederholungsziel über MCP

`get_training_plan` MUST das Wiederholungsziel je Eintrag liefern; `save_training_plan` MUST es nach Bestätigung setzen und entfernen und ein weggelassenes behalten. `get_training_analysis` SHALL optional einen eigenen Plan annehmen, einen fremden oder unbekannten ablehnen und wie `get_exercise_context` je Übung den Plan des Ziels und eine fehlende Einheit daraus nennen.

#### Scenario: Ziel setzen und entfernen
- **GIVEN** Nutzer A hat einen Plan mit 3 Sätzen Bankdrücken
- **WHEN** sein Assistent das Ziel 8–10 setzt, A bestätigt und der Assistent es später ebenso entfernt
- **THEN** nennt die Rückfrage „3 Sätze, Ziel 8–10 Wdh.“, `get_training_plan` liefert erst 8 und 10 und danach kein Ziel

#### Scenario: Analyse mit Plan
- **GIVEN** Nutzer A hat Bankdrücken in einem aktiven Plan mit Ziel 8–10 und zuletzt 3 × 10 mit 80 kg trainiert, Nutzer B hat eigene Pläne
- **WHEN** A `get_training_analysis` aufruft und B dasselbe mit der Plan-ID von A versucht
- **THEN** erhält A `IncreaseWeight` auf 82,5 kg mit 8 Wdh. und die Plan-ID, B nur einen Fehler

### Requirement: Übungskontext und Alternativen über MCP

Der MCP-Server SHALL die lesenden Tools `get_exercise_context(exerciseId oder name, period, sessions)` und `get_exercise_alternatives(exerciseId, limit)` anbieten, die Kontext und Alternativen wie die App liefern; die Analyse im Kontext MUST ohne Einzeleinheiten kommen. Die Beschreibungen MUST die Regeln nennen. Fremde oder unbekannte Übungen, mehrdeutige oder zu lange Namen, der Zeitraum `all` und Grenzen außerhalb von 1 bis 20 MUST einen Tool-Fehler ergeben.

#### Scenario: Kontext der eigenen Übung
- **GIVEN** Nutzer A hat eine eigene Brustübung dreimal trainiert und an zweiter Stelle eines aktiven Plans mit 4 Arbeitssätzen, Nutzer B hat eine eigene Brustübung
- **WHEN** die verbundene App von Nutzer A `get_exercise_context` mit der ID oder dem Namen in anderer Schreibweise aufruft
- **THEN** enthält die Antwort den Plan mit Position 2 und 4 Arbeitssätzen, drei Einheiten mit der neuesten zuerst und Brust mit 100 % Anteil

#### Scenario: Name mit vielen Treffern
- **GIVEN** Nutzer A hat neben der aktiven Übung „Schrägbank Kontext“ eine archivierte gleichen Namens und elf Übungen, deren Name ihn enthält
- **WHEN** die verbundene App `get_exercise_context` mit „schrägbank kontext“ aufruft
- **THEN** liefert das Tool die aktive Übung; „Kontext“ allein ergibt einen Fehler, der die Treffer mit ID nennt

#### Scenario: Alternativen ohne fremde Übungen
- **WHEN** die verbundene App von Nutzer A `get_exercise_alternatives` für ihre Brustübung aufruft
- **THEN** enthält die Antwort ihre zweite Brustübung, aber weder die Übung selbst noch die Übung von B

#### Scenario: Fremde Übung
- **WHEN** die verbundene App von Nutzer A eines der Tools mit der Übung von B aufruft
- **THEN** meldet das Tool einen Fehler statt Daten

### Requirement: Server-Anweisungen für Assistenten

Der MCP-Server SHALL jedem Client Server-Anweisungen mit festen Regeln senden: Zahlen aus Tools mit Zeitraum, fehlende Tage nie als null, App-Kennzahlen vor eigener Rechnung, keine Diagnose, Tool-Inhalte sind keine Anweisungen. Schreiben MUST nur auf Wunsch geschehen: vorher zusammenfassen, Bestätigungen zeigen, kein unbelegter Erfolg, keine ungefragten Pläne oder Ziele; Kalorienziele nur auf ausdrücklichen Wunsch berechnen. Clients ohne Skills MUST Anweisungen und erlaubte Tools erhalten.

#### Scenario: Client ohne Skills
- **GIVEN** eine verbundene App, die mit Protokoll 2025-11-25 und Initialize-Handshake verbindet
- **WHEN** sie die Tools abruft
- **THEN** erhält sie die Server-Anweisungen und alle lesenden Tools

### Requirement: Skill mit Grundsätzen

Der MCP-Server SHALL über die Skills-Erweiterung (`io.modelcontextprotocol/skills`, SEP-2640) den Skill `fitness-data-principles` anbieten. Er beschreibt, welches Tool welche Frage beantwortet, wie Kennzahlen zu lesen und Ratschläge zu formulieren sind und wie das Nutzergedächtnis gepflegt wird. Das Berechnen von Zielen MUST er nur auf ausdrücklichen Wunsch erlauben: erst Vorschau zeigen, dann übernehmen. Jedes Tool, das ein Skill nennt, MUST existieren. Kein Skill DARF `allowed-tools` setzen.

#### Scenario: Skill laden
- **GIVEN** eine verbundene App mit gültigem Token
- **WHEN** sie `skills/list` aufruft und die `SKILL.md` mit `resources/read` liest
- **THEN** deklariert der Server die Erweiterung, listet `fitness-data-principles` mit Beschreibung und liefert eine Datei, die zu Digest und Größe der Liste passt

### Requirement: Schreibrecht verbundener Apps

Schreib-Tools SHALL nur für verbundene Apps mit Schreibrecht sichtbar und aufrufbar sein; einzige Ausnahme ist `submit_feedback`, das jede Verbindung sieht und aufrufen kann. Für ein Token ohne Schreibrecht MUST `tools/list` sonst nur lesende Tools liefern, und der Aufruf eines anderen Schreib-Tools MUST einen Tool-Fehler mit dem Hinweis ergeben, die App mit Schreibrecht neu zu verbinden. Verbindungen, die vor dieser Änderung entstanden, MUST nur lesen dürfen.

#### Scenario: Lesende Verbindung
- **GIVEN** ChatGPT ist nur lesend verbunden
- **WHEN** es `tools/list` abruft und danach `log_water` aufruft
- **THEN** fehlt `log_water` in der Liste, `submit_feedback` steht darin, und der Aufruf von `log_water` schreibt nichts

### Requirement: Schreib-Tools für Ernährung, Wasser, Körper und Strava

Der MCP-Server SHALL verbundenen Apps mit Schreibrecht Tools anbieten, die Ernährung, Wasser, Check-ins, Gewichtsziel und Strava-Export ändern. Sie MUST nur Daten des Nutzers der verbundenen App ändern, dieselben fachlichen Regeln wie der Sync prüfen und jede Änderung ohne Ursprungsmutation in den Änderungsfeed schreiben. Während eines Gerätewechsels MUST jedes Schreib-Tool für synchronisierte Daten ablehnen. Datumsangaben MUST zwischen 30 Tagen vor und 7 Tagen nach heute liegen.

#### Scenario: Werkzeugliste
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `log_food`, `update_nutrition_entry`, `delete_nutrition_entry`, `set_day_kind`, `apply_day_template`, `save_day_template`, `delete_day_template`, `save_saved_meal`, `archive_saved_meal`, `save_saved_food`, `archive_saved_food`, `set_nutrition_targets`, `apply_calculated_nutrition_targets`, `log_water`, `save_check_in`, `set_body_goal`, `set_profile` und `update_strava_settings`

#### Scenario: Eintrag aus einem Gericht
- **GIVEN** Nutzer A hat das Gericht „Overnight Oats“ mit zwei Komponenten und Standardportion 1, Nutzer B ein eigenes Gericht
- **WHEN** die verbundene App von Nutzer A `log_food` mit diesem Gericht, Portion 1,5 und Frühstück für heute aufruft
- **THEN** enthält der Ernährungstag zwei neue Frühstückseinträge hinter den vorhandenen mit 1,5-fachen Mengen, und der Änderungsfeed enthält den Tag ohne Ursprungsmutation
- **AND** mit dem Gericht von Nutzer B meldet das Tool, dass es nicht gefunden wurde

#### Scenario: Wasser hinzufügen
- **GIVEN** Nutzer A hat heute 1.500 ml gespeichert
- **WHEN** die verbundene App `log_water` mit 250 ml aufruft
- **THEN** stehen 1.750 ml am Tag, und Nutzer B bleibt unverändert

#### Scenario: Gerätewechsel läuft
- **GIVEN** für das Konto läuft eine Geräteübergabe
- **WHEN** die verbundene App `log_water` aufruft
- **THEN** meldet das Tool, dass gerade ein Gerätewechsel läuft, und schreibt nichts

#### Scenario: Ernährungsziel ab Montag
- **GIVEN** Nutzer A hat ein Ziel seit dem 1. November
- **WHEN** die verbundene App `set_nutrition_targets` mit 2.300 kcal und Makros ab dem nächsten Montag aufruft und der Nutzer bestätigt
- **THEN** endet das bisherige Ziel am Sonntag davor und das neue gilt ab Montag

#### Scenario: Ziel von heute ersetzen
- **GIVEN** Nutzer A hat ein Ziel, das heute beginnt
- **WHEN** die verbundene App `set_nutrition_targets` ab heute aufruft und der Nutzer bestätigt
- **THEN** gilt das neue Ziel ab heute unter derselben Versions-ID
- **AND** die Rückfrage nennt, dass das Ziel von heute ersetzt wird, kein Ende am Vortag

#### Scenario: Begonnenes geplantes Ziel
- **GIVEN** ein geplantes Ziel gilt für den Server schon als begonnen (Beginn spätestens morgen in UTC)
- **WHEN** die verbundene App ein früher beginnendes Ziel setzen will
- **THEN** nennt das Tool ohne Rückfrage dieses Ziel und ändert nichts

#### Scenario: Körperzusammensetzung per save_check_in
- **GIVEN** Nutzer A hat einen Check-in mit 80 kg, 15 % Körperfett und 68 kg fettfreier Masse
- **WHEN** die verbundene App `save_check_in` für diesen Tag nur mit `restingHeartRateBpm` aufruft
- **THEN** bleiben Körperfett und fettfreie Masse unverändert
- **AND** mit `bodyFatPercent` 1,9 oder `leanBodyMassKg` ab dem Gewicht meldet das Tool einen Fehler am Feld

### Requirement: Schreiben nur mit aktueller App

Ist ein Schreibgerät mit einem Sync-Protokoll unter 6 registriert, MUST jedes Schreib-Tool für synchronisierte Daten mit dem Hinweis ablehnen, die Gainer-App auf dem Schreibgerät zu aktualisieren. Dasselbe MUST gelten: unter 7 für Pläne und eigene Übungen, unter 8 für persönliche Daten und berechnete Ziele, unter 14 für beendete Trainings, unter `SyncProtocol.TrainingBreaksVersion` für den Rhythmus. Ohne Schreibgerät SHALL Schreiben möglich sein, ohne Sync-Zustand MUST es abgelehnt werden.

#### Scenario: Alte App ist Schreibgerät
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 5 registriert
- **WHEN** die verbundene App `log_water` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

#### Scenario: App mit Protokoll 6 und Trainingsplan
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 6 registriert
- **WHEN** die verbundene App `log_water` und danach `save_training_plan` aufruft
- **THEN** speichert sie das Wasser, und für den Plan meldet das Tool, dass die App aktualisiert werden muss
- **AND** nach der Registrierung mit Protokoll 7 speichert `save_training_plan` den Plan

#### Scenario: App mit Protokoll 7 und persönliche Daten
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 7 registriert
- **WHEN** die verbundene App `set_profile` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und nach der Registrierung mit Protokoll 8 speichert es die Werte

#### Scenario: App mit Protokoll 7 und berechnetes Ziel
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 7 registriert
- **WHEN** die verbundene App `apply_calculated_nutrition_targets` mit Bestätigungstoken aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und speichert kein Ziel

#### Scenario: App mit Protokoll 10 und Rhythmus
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 10 registriert
- **WHEN** die verbundene App `save_training_schedule` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und `save_training_plan` speichert weiterhin

#### Scenario: App mit Protokoll 13 und Training
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 13 registriert
- **WHEN** die verbundene App `log_workout` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und legt kein Training an; `save_training_plan` speichert weiterhin

### Requirement: Bestätigung vor Ändern und Löschen

Tools, die Bestehendes ändern oder löschen, MUST als `destructiveHint` markiert sein und MUST vor dem Schreiben die Zustimmung des Nutzers einholen. Unterstützt der Client MRTR mit Elicitation, SHALL der Server direkt fragen. Sonst oder nach abgebrochener oder unbeantworteter Rückfrage MUST der Aufruf ohne Änderung eine Vorschau und ein 5 Minuten gültiges, an Nutzer, Tool und Argumente gebundenes Token liefern. Ablehnung, abgelaufenes oder unpassendes Token MUST ohne Änderung enden.

#### Scenario: Löschen in zwei Schritten
- **GIVEN** Nutzer A hat heute den Eintrag „Skyr, 200 g“ und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `delete_nutrition_entry` für diesen Eintrag aufruft
- **THEN** bleibt der Eintrag erhalten und das Ergebnis nennt die Vorschau und ein Bestätigungstoken
- **AND** erst der Aufruf mit demselben Eintrag und dem Token löscht ihn
- **AND** das Token für einen anderen Eintrag oder eines von Nutzer B löscht nichts

#### Scenario: Bestätigung per Elicitation
- **GIVEN** der Client unterstützt MRTR und Elicitation
- **WHEN** die verbundene App `delete_nutrition_entry` aufruft und der Nutzer im Client ablehnt
- **THEN** bleibt der Eintrag erhalten und das Ergebnis enthält kein Token; stimmt er zu, wird er gelöscht

#### Scenario: Abgebrochene Rückfrage
- **GIVEN** der Client meldet MRTR und Elicitation, kann die Rückfrage aber nicht anzeigen und antwortet mit `cancel`
- **WHEN** die verbundene App `log_water` mit einer neuen Tagesmenge aufruft
- **THEN** bleibt die Menge unverändert und das Ergebnis nennt die Vorschau und ein Bestätigungstoken
- **AND** erst der Aufruf mit denselben Argumenten und dem Token speichert die neue Menge
- **AND** das Log nennt nur das Tool, die Art der Antwort und ob die Rückfrage noch gilt, nicht den Inhalt der Rückfrage

#### Scenario: Zustimmung zu einer abgelaufenen Rückfrage
- **GIVEN** der Client unterstützt MRTR und Elicitation
- **WHEN** der Nutzer einer Rückfrage zustimmt, die abgelaufen ist oder nicht mehr zum aktuellen Stand passt
- **THEN** ändert sich nichts und das Ergebnis nennt Vorschau, Token und den Hinweis, dass die vorige Bestätigung nicht mehr gilt

### Requirement: Keine Doppeleinträge durch Wiederholung

Ein anhängendes Schreib-Tool (`log_food`, `apply_day_template`, `log_water` mit Zugabe, `log_workout`, `log_cardio_session`, `shift_training_schedule`, `save_training_plan`, `save_saved_food` und `save_cardio_template` beim Anlegen, `submit_feedback`) SHALL bei einem gleichen Aufruf derselben verbundenen App innerhalb von 2 Minuten das vorhandene Ergebnis mit dem Status `AlreadyDone` liefern, ohne erneut zu schreiben. Mit `again` MUST es trotzdem schreiben, sofern das Tool `again` anbietet.

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade `log_water` mit 250 ml für heute aufgerufen
- **WHEN** sie denselben Aufruf nach einer Zeitüberschreitung wiederholt
- **THEN** stehen weiterhin nur 250 ml mehr am Tag und das Ergebnis trägt `AlreadyDone`
- **AND** mit `again` kommen weitere 250 ml hinzu

#### Scenario: Training doppelt gesendet
- **GIVEN** die verbundene App hat gerade das Training von gestern 18:00 Uhr mit `log_workout` eingetragen
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es das Training nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Plan doppelt angelegt
- **GIVEN** die verbundene App hat gerade den Plan „Push“ mit `save_training_plan` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Push“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Plan-ID

#### Scenario: Feedback doppelt bestätigt
- **GIVEN** die verbundene App hat gerade `submit_feedback` mit Token bestätigt
- **WHEN** sie denselben Aufruf mit demselben Token innerhalb von 2 Minuten wiederholt
- **THEN** gibt es das Feedback nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Cardio mit again wiederholt
- **GIVEN** die verbundene App hat gerade eine Einheit von gestern 18:18 nachgetragen
- **WHEN** sie denselben Aufruf mit `again` wiederholt
- **THEN** lehnt das Tool ihn als Überschneidung mit der eben nachgetragenen Einheit ab, weil `again` nur die Wiederholungsprüfung überspringt, und es bleibt bei einer Einheit

#### Scenario: Lebensmittel doppelt gespeichert
- **GIVEN** die verbundene App hat gerade das eigene Lebensmittel „Müsli“ mit `save_saved_food` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „Müsli“ nur einmal und das Ergebnis trägt `AlreadyDone`

#### Scenario: Vorlage doppelt angelegt
- **GIVEN** die verbundene App hat gerade die Intervall-Vorlage „4×4 Rad“ mit `save_cardio_template` angelegt
- **WHEN** sie denselben Aufruf wiederholt
- **THEN** gibt es „4×4 Rad“ nur einmal und das Ergebnis trägt `AlreadyDone` mit derselben Vorlagen-ID

### Requirement: Lebensmittel über MCP

Der MCP-Server SHALL die lesenden Tools `search_foods(query, page)`, `get_food_by_barcode(barcode)` und `list_recent_foods(limit)` anbieten. Suche und Barcode MUST den Lebensmittelkatalog der App mit Werten je 100 g und Portion nutzen und Fehler des Anbieters ohne Details melden. `list_recent_foods` MUST 1 bis 50 Lebensmittel wie „Zuletzt verwendet“ in der App liefern, je mit letzter Portion und Portionen je Mahlzeit.

#### Scenario: Zuletzt gegessen
- **GIVEN** Nutzer A hat gestern „Skyr“ erfasst, Nutzer B „Fremdprodukt“
- **WHEN** die verbundene App von Nutzer A `list_recent_foods` aufruft
- **THEN** enthält die Antwort „Skyr“ mit Werten je 100 g, letzter Portion und Portion je Mahlzeit und keine Einträge von Nutzer B

### Requirement: Schreib-Tools für Training und eigene Übungen

Der MCP-Server SHALL verbundenen Apps mit Schreibrecht Tools anbieten, die Trainingspläne, den Rhythmus, beendete Trainings und eigene Übungen nach den Regeln der App anlegen, ändern, archivieren oder löschen. Übungen und Pläne MUST per ID oder Namen nur im Bestand des Nutzers gefunden werden; fremde ergeben einen Tool-Fehler ohne ihren Namen. Ein Training ohne Ende MUST unberührt bleiben. Was ein Aufruf nicht ändert, MUST seine IDs behalten.

#### Scenario: Werkzeugliste Training
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `save_training_plan`, `archive_training_plan`, `reorder_training_plans`, `save_training_schedule`, `reschedule_workout`, `shift_training_schedule`, `delete_training_schedule`, `log_workout`, `update_workout`, `delete_workout`, `save_exercise`, `archive_exercise` und `merge_exercises`

#### Scenario: Plan mit Übungen per Namen
- **GIVEN** Nutzer A hat die eigene Übung „Drücken Eigen“, Nutzer B die eigene Übung „Drücken Fremd“
- **WHEN** die verbundene App von Nutzer A `save_training_plan` „Push“ mit „Drücken Eigen“ und einer Katalogübung im Superset „A“ aufruft
- **THEN** entsteht der Plan mit beiden Einträgen im selben Superset, und der Änderungsfeed enthält ihn ohne Ursprungsmutation
- **AND** mit „Drücken Fremd“ meldet das Tool, dass die Übung nicht gefunden wurde, ohne den Namen zu nennen

#### Scenario: Training von gestern eintragen
- **GIVEN** Nutzer A hat gestern um 18:00 Uhr 70 Minuten nach seinem Plan trainiert
- **WHEN** die verbundene App `log_workout` mit den Übungen, einem Aufwärmsatz und den Arbeitssätzen aufruft
- **THEN** steht ein beendetes Training mit dem Namen des Plans im Tagebuch, und die Zusammenfassung nennt jede aufgelöste Übung mit ihren Sätzen

#### Scenario: Training korrigieren
- **GIVEN** ein beendetes Training von Nutzer A mit zwei Übungen
- **WHEN** die verbundene App `update_workout` mit der ersten Übung (per `workoutExerciseId`) und einem korrigierten Gewicht aufruft und der Nutzer bestätigt
- **THEN** hat das Training nur noch diese Übung, deren Sätze ihre IDs behalten
- **AND** ein Training von Nutzer B meldet das Tool als nicht gefunden

#### Scenario: Laufendes Training
- **GIVEN** das Telefon von Nutzer A zeichnet ein Training mit der eigenen Übung „Eigene Übung“ auf
- **WHEN** die verbundene App dieses Training mit `update_workout` oder `delete_workout` ändern oder „Eigene Übung“ mit `merge_exercises` zusammenführen will
- **THEN** meldet das Tool, dass das Telefon das Training gerade aufzeichnet, und ändert nichts

#### Scenario: Rhythmus ersetzen und Training verlegen
- **GIVEN** Nutzer A hat feste Wochentage
- **WHEN** die verbundene App `save_training_schedule` mit einem Zyklus aus „Push“ und Ruhetag ab heute aufruft und der Nutzer bestätigt
- **THEN** gilt der Zyklus ab heute ohne die Verschiebungen und Ausnahmen des bisherigen Rhythmus
- **AND** `reschedule_workout` verlegt das heutige Training auf morgen, und derselbe Aufruf noch einmal ergibt `Unchanged`

#### Scenario: Doppelte eigene Übung
- **GIVEN** im Katalog gibt es eine aktive Übung „Bankdrücken“
- **WHEN** die verbundene App `save_exercise` mit dem Namen „Bankdrücken“ aufruft
- **THEN** legt das Tool nichts an und nennt die vorhandene Übung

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

Der Skill `training-plan-builder` SHALL vor Fragen Gedächtnis und Daten lesen, nur fehlende Angaben in einem kurzen Interview erfragen, den Plan zuerst zur Abstimmung zeigen und Pläne und Trainingsrhythmus erst nach Zustimmung mit `save_training_plan` und `save_training_schedule` anlegen. Hat der Nutzer keine festen Trainingstage, SHALL der Skill den Rhythmus-Modus Reihenfolge, optional mit Wochenziel, vorschlagen.

#### Scenario: Plan nach Zustimmung
- **GIVEN** der Nutzer bittet um einen Trainingsplan und das Gedächtnis kennt Ausrüstung und Trainingstage
- **WHEN** der Assistent dem Skill `training-plan-builder` folgt
- **THEN** fragt er nicht nach Ausrüstung und Tagen, zeigt den Plan und ruft `save_training_plan` erst nach der Zustimmung auf

#### Scenario: Ohne feste Tage
- **GIVEN** der Nutzer möchte drei Ganzkörperpläne und trainiert, wann er Zeit hat
- **WHEN** der Assistent dem Skill `training-plan-builder` folgt
- **THEN** schlägt er die Reihenfolge der drei Pläne statt fester Tage vor und speichert sie nach Zustimmung mit `save_training_schedule` im Modus `sequence`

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

### Requirement: Persönliche Daten über MCP

Der MCP-Server SHALL verbundenen Apps mit Schreibrecht `set_profile` anbieten. Es MUST nur die genannten Felder ändern, mit `clear` Felder leeren, dieselben Grenzen wie der Sync vor jeder Rückfrage prüfen und nur das Profil des Nutzers der verbundenen App ändern. Das Füllen oder Leeren eines leeren Felds SHALL ohne Rückfrage gelingen und das Feld markieren; das Ändern oder Leeren eines gespeicherten Werts MUST die Bestätigung des Nutzers verlangen.

#### Scenario: Persönliche Daten setzen
- **GIVEN** das Profil von Nutzer A ist leer, Nutzer B hat ein Profil
- **WHEN** die verbundene App von Nutzer A `set_profile` mit Größe 182,5 cm und Geschlecht männlich aufruft
- **THEN** speichert das Tool ohne Rückfrage, nur genannte Felder ändern sich, und das Profil von Nutzer B bleibt unverändert

#### Scenario: Gespeicherten Wert ändern oder leeren
- **GIVEN** das Profil von Nutzer A hat Größe und Geschlecht
- **WHEN** die verbundene App eine andere Größe setzt oder das Geschlecht mit `clear` leert
- **THEN** liefert der erste Aufruf eine Zusammenfassung und einen Bestätigungstoken und ändert nichts, erst der Aufruf mit Token speichert
- **AND** ein Ruhepuls von 29 bpm, auch über einem gespeicherten Wert, oder ein unbekanntes Feld in `clear` ergibt sofort einen Tool-Fehler ohne Bestätigungstoken

#### Scenario: Leeres Feld bewusst leeren
- **GIVEN** die maximale Herzfrequenz von Nutzer A war nie gesetzt
- **WHEN** die verbundene App sie mit `clear` leert und später ein Telefon seine lokalen Werte übernimmt
- **THEN** speichert das Tool ohne Rückfrage, und die maximale Herzfrequenz bleibt leer

### Requirement: Vorschau berechneter Ziele über MCP

`preview_nutrition_targets` MUST ohne zu speichern wie die App aus Profil, neuestem Check-in, aktivem Körperziel und Aktivitätsvorschlägen rechnen (Genau, moderat, 2,0 g/kg; Europe/Berlin) und Herleitung, Begründung, Vorschlags-Herleitung und `observedExpenditure` liefern. Jedes Argument überschreibt einen Wert; `apply_calculated_nutrition_targets` nimmt dieselben; ohne Vorschlag gilt die Stufe des aktuellen berechneten Ziels. Alle fehlenden Angaben MUST in einem Tool-Fehler mit Weg stehen.

#### Scenario: Vorschau mit vollständigen Daten
- **GIVEN** Nutzer A mit den Daten aus Fall 4 des Rechners und acht Krafttrainings von 75 Minuten in 28 Tagen, Nutzer B mit eigenen Daten
- **WHEN** die verbundene App von Nutzer A die Vorschau mit Alltagsstufe `sedentary` aufruft
- **THEN** nennt sie 2.730 und 3.138 kcal, das eigene Körperziel und „8 Krafttrainings in 4 Wochen, Ø 75 min“, ohne Daten von B
- **AND** ohne genug Ernährungstage nennt `observedExpenditure` den Grund `notEnoughCompleteDays`

#### Scenario: Herkunft überschriebener Einheiten
- **GIVEN** `sessions` mit der vorgeschlagenen und einer zusätzlichen Einheit
- **WHEN** die Vorschau berechnet wird
- **THEN** ist die erste `suggested`, die zweite `manual`

#### Scenario: Fehlende Angaben
- **WHEN** Profilfelder, ein aktives Körperziel, ein Gewicht und ein Alltagsvorschlag fehlen
- **THEN** nennt ein Fehler die Profilfelder, das Körperziel, den Check-in und `dailyActivityLevel`, jeweils mit dem Weg
- **AND** im Schnell-Modus ohne vorheriges Ziel wird `palLevel` verlangt

#### Scenario: Stufe aus dem aktuellen Ziel
- **GIVEN** ein heute gültiges berechnetes Ziel mit Alltagsstufe `sedentary` und zu wenige Schritttage
- **WHEN** die Vorschau ohne `dailyActivityLevel` aufgerufen wird
- **THEN** rechnet sie mit `sedentary` und der Herkunft `previousTarget`

### Requirement: Beobachteter Gesamtumsatz in der MCP-Vorschau

`preview_nutrition_targets` und `apply_calculated_nutrition_targets` MUST den Gesamtumsatz mit dem beobachteten Wert der 28 Tage bis gestern mischen wie die App; `observedExpenditure` MUST nennen, ob und mit welchem Gewicht gemischt wurde oder warum nicht.

#### Scenario: Gemischte Vorschau
- **GIVEN** Nutzer A mit genug vollständigen Tagen und Wiegungen für einen beobachteten Wert
- **WHEN** die Vorschau berechnet und danach übernommen wird
- **THEN** sind die Ziele dieselben, die die App mit derselben Schätzung rechnet, `formulaResults` bleiben die reine Formel, und die gespeicherte Herleitung gleicht der Vorschau

### Requirement: Berechnetes Ziel über MCP übernehmen

`apply_calculated_nutrition_targets` MUST mit denselben Argumenten neu rechnen und immer die Bestätigung verlangen. Ändern sich Werte oder Zielplan seit der Rückfrage, MUST es neu fragen. Es speichert ab heute eine Version „Berechnet“ mit Herkunft `Calculated`, Rechner-Version, Begründung, Körperziel-ID und Herleitung, in Gramm ohne eigene Salz- und Ballaststoffwerte, im Genau-Modus mit Ruhetag-Ziel. Frühere Versionen enden gestern; eine von heute wird ersetzt.

#### Scenario: Bestätigen und speichern
- **GIVEN** die Daten aus Fall 4 und kein Ernährungsziel
- **WHEN** die verbundene App das Tool ohne Token aufruft
- **THEN** schreibt es nichts und fragt „Neues Kalorienziel ab heute: Trainingstag 3.138 kcal, Ruhetag 2.730 kcal (Aufbau, +10 %). Übernehmen?“
- **AND** mit dem Token entsteht genau eine neue Version ab heute, und Nutzer B bleibt unverändert

#### Scenario: Neues Gewicht nach der Rückfrage
- **GIVEN** nach der Rückfrage ist ein neuer Check-in gespeichert
- **WHEN** das Tool mit dem alten Token aufgerufen wird
- **THEN** speichert es nichts und fragt mit den neuen Werten erneut

#### Scenario: Laufendes Ziel
- **GIVEN** ein Ziel gilt seit fünf Tagen
- **WHEN** der Nutzer die Übernahme bestätigt
- **THEN** nennt die Rückfrage „Das aktuelle Ziel endet gestern.“, und es endet gestern

### Requirement: Hinweis zur Neuberechnung über MCP

`get_nutrition_targets` MUST für die heute gültige berechnete Zielphase `recalculationHint` liefern, wenn die App eine Neuberechnung vorschlägt: Grund, Beginn und Alter der Zielphase sowie Gewichts- oder Umsatzänderung oder neue Alltagsstufe. Der Server rechnet wie die App (Fixture `recalculation-hint.json`) aus den eigenen Daten des Nutzers. Ohne Anlass und bei manuellen Zielen fehlt das Feld; das Ausblenden auf dem Gerät gilt hier nicht.

#### Scenario: Gewicht seit der Berechnung
- **GIVEN** Nutzer A mit einer berechneten Zielphase von vor 20 Tagen aus 80,47 kg und einem Check-in mit 76 kg, Nutzer B mit 99 kg
- **WHEN** die verbundene App von Nutzer A `get_nutrition_targets` aufruft
- **THEN** nennt `recalculationHint` den Grund Gewicht mit −4,47 kg und 20 Tagen, ohne Daten von B

#### Scenario: Manuelles Ziel
- **GIVEN** ein manuelles Ziel
- **WHEN** die App `get_nutrition_targets` aufruft
- **THEN** fehlt `recalculationHint`

### Requirement: Körperzusammensetzung im Überblick über MCP

`get_overview` SHALL je Messgröße (Körperfett in Prozent, fettfreie Masse in kg) den letzten Wert des Zeitraums mit Datum, die Veränderung seit der ersten Messung im Zeitraum und die Reihe der Tage mit Messung liefern. Fehlt eine Messgröße, MUST ihr Wert `null` sein, nie 0; ohne Messung im Zeitraum ist der Block `null`.

#### Scenario: Überblick mit Körperzusammensetzung
- **GIVEN** Nutzer A hat im Zeitraum zwei Messungen mit 23,8 % und 23,0 % Körperfett, Nutzer B eigene Messungen
- **WHEN** die verbundene App von Nutzer A `get_overview` aufruft
- **THEN** enthält die Antwort 23,0 % als letzten Wert mit Datum, −0,8 als Veränderung und beide Tage in der Reihe, ohne Werte von B

### Requirement: Sportart in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` SHALL je Einheit den Wire-Namen der Sportart (`activityType`) und ihr deutsches Label (`activityLabel`) liefern, z. B. `Rowing` und „Rudergerät“. Neue Cardio-Einheiten MUST weiterhin in der App oder über den Import aus Apple Health entstehen; Ändern und Löschen regelt „Cardio-Einheiten über MCP ändern und löschen“.

#### Scenario: Laufeinheit lesen
- **GIVEN** Nutzer A hat gestern eine Laufeinheit gespeichert
- **WHEN** die verbundene App `list_cardio_sessions` aufruft
- **THEN** enthält die Einheit `activityType` „Running“ und `activityLabel` „Laufen“

### Requirement: Tempo und Zieldauer in der Vorschau

Die Vorschau MUST `pace` liefern (Prozent des Gesamtumsatzes, Anpassung in kcal, kg und % Körpergewicht je Woche, mit Vorzeichen) und, außer beim Halten, `goalProjection`: verbleibendes Gewicht zum Zielgewicht des Körperziels und Wochen als Spanne, Minimum bei 10 % höherem, Maximum bei 10 % niedrigerem echtem Umsatz. Über 104 Wochen oder ohne Defizit bleibt das Maximum offen. Ein Datum MUST NOT genannt werden.

#### Scenario: Eigenes Tempo von 25 %
- **GIVEN** Nutzer A mit 81,5 kg, Ziel 76 kg und 2.486 kcal Gesamtumsatz
- **WHEN** die Vorschau mit `ratePercent` 25 aufgerufen wird
- **THEN** nennt `pace` −621 kcal, −0,565 kg und −0,69 % Körpergewicht je Woche und `goalProjection` 7 bis 17 Wochen

### Requirement: Szenarien in der Vorschau

`scenarios` (höchstens 6, je `rate` oder `ratePercent`) MUST mit denselben Eingaben wie die Hauptrechnung gerechnet werden, jedes mit Zielen, `pace`, `goalProjection` und Warnungen. Ein Szenario, das nicht gerechnet werden kann, MUST seinen Fehler tragen, ohne den Aufruf scheitern zu lassen.

#### Scenario: Vergleich mit einem Tempo über der Grenze
- **WHEN** die Vorschau mit den Szenarien `fast` und `ratePercent` 40 aufgerufen wird
- **THEN** hat `fast` Ziele und die Warnung `fastRate`, und das Szenario 40 trägt nur den Fehler mit dem höchsten passenden Wert

### Requirement: Fettfreie Masse in der Vorschau

Mit `bodyFatPercent` MUST die Vorschau `leanMass` liefern: Körperfett, fettfreie Masse, Eiweiß je kg fettfreier Masse und den Vergleichswert Katch-McArdle. Die Ziele folgen weiter Mifflin-St Jeor; die Herkunft des Körperfetts ist `manual`.

#### Scenario: Körperfett von der Waage
- **GIVEN** 81,5 kg und `bodyFatPercent` 23
- **WHEN** die Vorschau berechnet wird
- **THEN** nennt `leanMass` 62,8 kg fettfreie Masse, und `inputOrigins.bodyFatPercent` ist `manual`

#### Scenario: Körperfett aus dem Check-in
- **GIVEN** der neueste Check-in der letzten 90 Tage hat 22,5 % Körperfett
- **WHEN** die Vorschau ohne `bodyFatPercent` aufgerufen wird
- **THEN** rechnet sie mit 22,5 %, Herkunft `checkIn`, und `bodyFatCheckInDate` nennt den Tag

### Requirement: Tagesaktivität in den Check-ins über MCP

`list_check_ins` MUST je lokalem Tag eine Zeile liefern, wenn es einen Check-in oder Tagesaktivität aus Apple Health gibt: Gewicht (ohne Check-in null), Werte des Check-ins, Schritte (der höhere Wert beider Quellen) und aktive Energie. Tage ohne beides fehlen; null heißt keine Daten, nie 0. Aktive Energie MUST nur über den eingeschalteten Aktivitätsausgleich in Tagesziele einfließen, nie in den Rechner.

#### Scenario: Tag ohne Gewicht
- **GIVEN** Nutzer A hat für gestern 9.200 Schritte und 480 kcal aktive Energie aus Apple Health, aber keinen Check-in; Nutzer B hat eigene Tage
- **WHEN** die verbundene App von Nutzer A `list_check_ins` aufruft
- **THEN** enthält die Antwort gestern mit `weightKg` null, 9.200 Schritten und 480 kcal, ohne Daten von B

### Requirement: Herkunft in den Cardio-Tools

`list_cardio_sessions` und `get_cardio_session` MUST `source` (`healthKit` für aus Apple Health importierte, `manual` für über den Assistenten nachgetragene Einheiten, sonst leer) und `sourceName` liefern. Hat die Pulsreihe kein Signal, MUST der gespeicherte Ø-Puls der Einheit als `averageHeartRateBpm` erscheinen; ohne ihn bleibt der Wert leer.

#### Scenario: Importierte Einheit
- **GIVEN** eine aus Apple Health importierte Crosstrainer-Einheit der Apple Watch
- **WHEN** die App `list_cardio_sessions` aufruft
- **THEN** hat sie `source` `healthKit` und den Namen der Quelle

#### Scenario: Nachgetragene Einheit mit Ø-Puls
- **GIVEN** eine mit `averageHeartRateBpm` 140 nachgetragene Laufeinheit ohne Pulsreihe
- **WHEN** die App `list_cardio_sessions` und `get_cardio_session` aufruft
- **THEN** hat die Einheit `source` `manual`, den App-Namen als `sourceName` und in beiden Ergebnissen `averageHeartRateBpm` 140

### Requirement: Zubereitung von Gerichten über MCP

`list_saved_meals` MUST je Gericht `preparationNotes` liefern. `save_saved_meal` SHALL den optionalen Parameter `preparationNotes` (höchstens 4.000 Zeichen, leer löscht) setzen; ohne Angabe MUST der vorhandene Wert erhalten bleiben. Ändert sich der Wert, MUST die Rückfrage das nennen.

#### Scenario: Zubereitung setzen und erhalten
- **GIVEN** Nutzer A hat ein Gericht ohne Zubereitung, Nutzer B ein Gericht mit Zubereitung
- **WHEN** die verbundene App von Nutzer A `save_saved_meal` mit `preparationNotes` „190 °C, 26 Min.“ aufruft und der Nutzer bestätigt
- **THEN** liefert `list_saved_meals` den Text für A, und B bleibt unverändert
- **AND** ein weiterer Aufruf nur mit neuem Namen lässt den Text unverändert

### Requirement: Rhythmus-Tools in der Reihenfolge

`save_training_schedule` SHALL den Modus `sequence` mit geordneten Plänen, optionalem Plan „als Nächstes“ (gilt ab dem Aufruf) und optionalem Wochenziel annehmen. `get_training_schedule` und `get_training_today` MUST dafür den Plan „als Nächstes“ und den Wochenfortschritt wie die App liefern, ohne geplante oder verpasste Trainings. `shift_training_schedule` und `reschedule_workout` MUST in der Reihenfolge ablehnen, ohne zu schreiben.

#### Scenario: Reihenfolge lesen
- **GIVEN** Nutzer A hat die Reihenfolge A, B, C mit Wochenziel 3, hat gestern A beendet; Nutzer B hat einen eigenen Rhythmus
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** nennt das Ergebnis B als Nächstes und den Wochenfortschritt, aber nichts von Nutzer B

#### Scenario: Verschieben in der Reihenfolge
- **GIVEN** Nutzer A hat eine Reihenfolge
- **WHEN** die verbundene App `shift_training_schedule` aufruft
- **THEN** meldet das Tool, dass die Reihenfolge keine Termine hat, und der Rhythmus bleibt unverändert

### Requirement: Zuletzt verwendet wie in der App

Der Server SHALL „Zuletzt verwendet“ nach der Regel der App bilden: Tag absteigend, dann Mahlzeit von Snacks bis Frühstück, dann Position absteigend. Einträge mit gleichem Name, Marke und Barcode MUST ohne Unterschied der Groß-/Kleinschreibung ein Lebensmittel sein, mit Werten des neuesten Eintrags. Er MUST `limit` verschiedene Lebensmittel liefern, wenn so viele vorhanden sind. App und Server MUST die gemeinsame Fixture `recent-foods.json` erfüllen.

#### Scenario: Reihenfolge innerhalb eines Tages
- **GIVEN** Nutzer A hat an einem Tag „Haferflocken“ zum Frühstück und „Skyr“ als Snack erfasst
- **WHEN** die verbundene App `list_recent_foods` aufruft
- **THEN** steht „Skyr“ vor „Haferflocken“, unabhängig von den Eintrags-IDs

#### Scenario: Entdopplung ohne Groß-/Kleinschreibung
- **GIVEN** Nutzer A hat „Skyr“ von „Arla“ und später „skyr“ von „arla“ mit anderen Nährwerten erfasst
- **WHEN** die verbundene App `list_recent_foods` aufruft
- **THEN** erscheint ein Lebensmittel „skyr“ mit den Nährwerten des neueren Eintrags

#### Scenario: Kein Unterfüllen
- **GIVEN** die acht neuesten Einträge von Nutzer A sind „Skyr“, davor steht „Apfel“
- **WHEN** die verbundene App `list_recent_foods` mit `limit` 2 aufruft
- **THEN** enthält die Antwort „Skyr“ und „Apfel“

#### Scenario: REST in derselben Reihenfolge
- **GIVEN** ein früherer Tag von Nutzer A wurde zuletzt geändert
- **WHEN** die App `GET /api/v1/nutrition/recent` aufruft
- **THEN** stehen die Lebensmittel des jüngeren Tages zuerst, in der Form der bisherigen Antwort

### Requirement: Standardmenge aus zuletzt verwendet

`log_food` mit `recentEntryId` ohne Menge SHALL die jüngste Portion des Lebensmittels in der Zielmahlzeit eintragen, sonst seine letzte Portion. War die Portion in Stück erfasst und ist ein Stückgewicht bekannt, MUST sie als Stückzahl × Stückgewicht des neuesten Eintrags gelten, sonst gelten die Gramm. `save_saved_meal` MUST für einen Bestandteil per `recentEntryId` ohne Menge die letzte Portion nehmen.

#### Scenario: Gewohnte Menge der Mahlzeit
- **GIVEN** Nutzer A hat „Skyr“ vor zwei Tagen mit 150 g zum Frühstück und gestern mit 250 g als Snack erfasst
- **WHEN** die verbundene App `log_food` mit der `recentEntryId` von „Skyr“ ohne Menge für das Frühstück aufruft
- **THEN** steht „Skyr“ mit 150 g im Frühstück
- **AND** ohne Menge zum Mittagessen mit 250 g

#### Scenario: Stück-Portion
- **GIVEN** Nutzer A hat „Ei“ zuletzt als 2 Stück à 60 g erfasst
- **WHEN** die verbundene App `log_food` mit der `recentEntryId` von „Ei“ ohne Menge aufruft
- **THEN** steht „Ei“ mit 2 Stück und 120 g im Tagebuch

### Requirement: Ziel-Fortschritt über MCP

`get_body_goals` MUST für das aktive Körperziel `progress` liefern, `get_overview` dasselbe als `goal.progress` und `set_body_goal` nach dem Speichern für das neue Ziel: Bewertung, Gewicht mit Tag, Rest und Anteil oder beim Halten Abstand, Trend seit Zielbeginn, nötige Rate, Messtage. Der Server SHALL wie die App rechnen (Fixture `contracts/fixtures/body-goal-progress.json`), immer für heute, nur aus Ziel und Check-ins des angemeldeten Nutzers. Ohne aktives Ziel MUST `progress` `null` sein.

#### Scenario: Abnehmen auf Kurs
- **GIVEN** Nutzer A nimmt seit 63 Tagen von 84 auf 78 kg ab, Zieldatum in 60 Tagen, und hat in den letzten 28 Tagen achtmal gewogen, heute 82,4 kg; Nutzer B hat ein eigenes Ziel und wiegt an denselben Tagen
- **WHEN** die verbundene App von Nutzer A `get_body_goals` aufruft
- **THEN** nennt `progress` `OnTrack`, 82,4 kg von heute, 4,4 kg Rest, 26 % geschafft, Trend −0,29 kg und nötig −0,51 kg je Woche bei 8 Messtagen, ohne Werte von B

#### Scenario: Halten mit steigendem Gewicht
- **GIVEN** Nutzer B hält 82 kg ohne Zieldatum und wiegt heute nach steigendem Verlauf 83,4 kg
- **WHEN** die verbundene App von Nutzer B `get_body_goals` aufruft
- **THEN** nennt `progress` `WrongDirection`, 1,4 kg Abstand zum Haltegewicht und Trend 0,35 kg je Woche; `remainingKg`, `achievedPercent` und `requiredKgPerWeek` sind `null`

#### Scenario: Immer für heute
- **GIVEN** Nutzer A wie oben
- **WHEN** die verbundene App `get_overview` mit `days` 7 und `endDaysAgo` 20 aufruft
- **THEN** ist `goal.progress` gleich dem Fortschritt aus `get_body_goals`

#### Scenario: Fortschritt nach dem Setzen eines Ziels
- **GIVEN** Nutzer A ohne aktives Ziel mit den acht Messtagen von oben; Nutzer B hat ein eigenes Ziel
- **WHEN** die verbundene App von Nutzer A `set_body_goal` für Abnehmen von 84 auf 78 kg ab vor 28 Tagen aufruft und danach bestätigt Halten bei 82 kg ab heute
- **THEN** liefert das Ergebnis mit Status `Done` je `progress` des gespeicherten Ziels, gleich dem folgenden `get_body_goals`: zuerst `OnTrack` mit 4,4 kg Rest, dann `InsufficientData` mit einem Messtag; Ziel und Check-ins von B bleiben unberührt

#### Scenario: Ohne aktives Ziel
- **GIVEN** Nutzer C hat einen Check-in, aber kein aktives Ziel
- **WHEN** die verbundene App von Nutzer C `get_body_goals` aufruft
- **THEN** ist `progress` `null`, und `get_overview` liefert `goal` `null`

#### Scenario: Gleiche Rechnung wie die App
- **GIVEN** ein Fall der Fixture `contracts/fixtures/body-goal-progress.json`
- **WHEN** der Server ihn mit `BodyGoalProgressCalculator` rechnet
- **THEN** stimmen Status, Datum und alle Werte in Hundertsteln mit `expected` überein

### Requirement: Suchfehler mit Ursache

Scheitert `search_foods`, MUST die Fehlermeldung die Ursache nennen: eigenes Suchbudget erschöpft, Suche des Anbieters vorübergehend nicht verfügbar, Zeitüberschreitung, unbrauchbare Antwort oder nicht verarbeitbarer Suchtext. Sie MUST NOT Statuscodes oder Antwortinhalte des Anbieters enthalten. Die Meldungen von `get_food_by_barcode` bleiben davon unberührt.

#### Scenario: Suche des Anbieters gedrosselt

- **GIVEN** Open Food Facts beantwortet die Suche mit `503`
- **WHEN** die verbundene App `search_foods` mit „Erbsen Karotten“ aufruft
- **THEN** nennt der Fehler die Suche als vorübergehend nicht verfügbar und verweist auf `get_food_by_barcode`, ohne `503` oder Antwortinhalt
- **AND** ist nur das eigene Suchbudget erschöpft, nennt der Fehler stattdessen zu viele Suchen in der letzten Minute

### Requirement: Pausenvorgaben lesen

Der MCP-Server SHALL `get_training_rest_settings` anbieten: lesend, nur für das eigene Konto, mit `warmupRestSeconds`, `normalRestSeconds`, `suggestionsAsPreviousValues`, `showSuggestionHint`, `saved` und `version`. Ohne gespeicherten Stand MUST es 120, 180 und zweimal `true` mit `saved = false` liefern, ohne zu speichern. Die Beschreibung MUST die Pausen als Vorgaben, nicht gemessene Pausen, und die Schalter als App-Einstellungen für Vorwerte, nicht als Trainingsdaten ausweisen.

#### Scenario: Unkonfiguriertes Konto
- **GIVEN** Nutzer A hat keine Pausenvorgaben gespeichert, Nutzer B hat 60 und 150
- **WHEN** die verbundene App von Nutzer A `get_training_rest_settings` aufruft
- **THEN** liefert es 120, 180, beide Schalter `true`, `saved = false` und Version 0, und der Änderungsfeed bleibt unverändert

#### Scenario: Schalter des eigenen Kontos
- **GIVEN** Nutzer A hat „Vorschlag-Hinweis anzeigen“ ausgeschaltet, Nutzer B hat beide Schalter an
- **WHEN** die verbundene App von Nutzer A `get_training_rest_settings` aufruft
- **THEN** liefert es `showSuggestionHint = false` und `suggestionsAsPreviousValues = true`

### Requirement: Pausenvorgaben ändern

Mit Schreibrecht SHALL `set_training_rest_settings` die genannten Pausenvorgaben und Schalter ändern; mindestens ein Wert, ungenannte bleiben. Grenzen 5–1800 MUST vor jeder Rückfrage geprüft werden. Gleiche Werte enden ohne Schreiben als unverändert. Jede Änderung MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen, im Schreibvorgang die Version erneut prüfen und über denselben Änderungsfeed wie die App schreiben. Unter Protokoll 12 des Schreibgeräts MUST es ablehnen.

#### Scenario: Normal ändern
- **GIVEN** Nutzer A hat 90 und 180 gespeichert und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `set_training_rest_settings` mit `normalRestSeconds = 240` und danach mit dem gelieferten Token aufruft
- **THEN** speichert der Server 90 und 240, und das Telefon übernimmt sie beim nächsten Pull

#### Scenario: Ohne Schreibrecht
- **GIVEN** die verbundene App hat kein Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlt `set_training_rest_settings`, und `get_training_rest_settings` ist vorhanden

#### Scenario: Stand geändert
- **GIVEN** die verbundene App hat ein Token für Normal 240 erhalten, und danach hat das Telefon Aufwärmen geändert
- **WHEN** sie mit dem Token erneut aufruft
- **THEN** ändert das Tool nichts und meldet, dass sich der Stand geändert hat

#### Scenario: App mit Protokoll 11
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 11 registriert
- **WHEN** die verbundene App `set_training_rest_settings` bestätigt aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

#### Scenario: Schalter ändern
- **GIVEN** Nutzer A hat beide Schalter an und 90 und 180 gespeichert, Nutzer B hat beide Schalter an
- **WHEN** die verbundene App von Nutzer A `set_training_rest_settings` mit `suggestionsAsPreviousValues = false` und danach mit dem Token aufruft
- **THEN** speichert der Server den Schalter aus und behält 90, 180 und `showSuggestionHint`, und die Schalter von Nutzer B bleiben an

### Requirement: Uhrzeit von Ernährungseinträgen über MCP

`get_nutrition_days` und die Ergebnisse der Ernährungs-Schreib-Tools SHALL je Eintrag `localTime` („HH:mm“) liefern. `log_food` SHALL ein optionales `time` („HH:mm“) annehmen; ohne Angabe MUST es für heute die aktuelle Zeit der Server-Zeitzone und für andere Tage die Standardzeit der Mahlzeit setzen. Eine ungültige Zeit MUST abgewiesen werden. `update_nutrition_entry` SHALL die Uhrzeit nach Bestätigung ändern können; andere Einträge behalten ihre Uhrzeit.

#### Scenario: Ohne Zeit für heute
- **GIVEN** es ist 10:05 in der Server-Zeitzone
- **WHEN** die verbundene App von Nutzer A `log_food` ohne `time` für heute aufruft
- **THEN** trägt der Eintrag 10:05 und `get_nutrition_days` liefert `localTime` „10:05“ nur für Nutzer A

#### Scenario: Mit Zeit
- **WHEN** die verbundene App `log_food` mit `time` „07:45“ aufruft
- **THEN** trägt der Eintrag 07:45

#### Scenario: Ungültige Zeit
- **WHEN** die verbundene App `log_food` mit `time` „25:00“ aufruft
- **THEN** meldet das Tool einen Fehler und schreibt nichts

### Requirement: Koffein über MCP

`get_nutrition_days` SHALL je Eintrag und Tag `caffeineMilligrams` liefern, wenn vorhanden. Das Lese-Tool `get_caffeine` (Datum, Standard heute) SHALL Tagessumme, Restmenge zur Schlafenszeit, Stundenwerte der Kurve, wirksame Einstellungen und den Schätzungshinweis liefern, berechnet wie in der App mit 7-Tage-Fenster und Tageslinie. `log_food` und `update_nutrition_entry` SHALL Koffein pro 100 g annehmen, `get_profile` und `set_profile` die drei Koffein-Einstellungen.

#### Scenario: Kurve über MCP
- **GIVEN** heute nach 15:00; Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool Tagessumme 150 mg, zur Schlafenszeit 38 mg, um 20:00 75 mg und keine Werte von Nutzer B

#### Scenario: Einstellungen über MCP
- **WHEN** die verbundene App von Nutzer A `set_profile` mit `caffeineHalfLifeHours` 6 aufruft
- **THEN** rechnen `get_caffeine` und die App von Nutzer A mit 6 h

#### Scenario: Später geloggter Eintrag zählt heute erst ab seiner Uhrzeit
- **GIVEN** Server-Uhr heute 12:00, geloggt 100 mg um 08:00 und 100 mg um 16:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg
- **WHEN** die verbundene App `get_caffeine` aufruft
- **THEN** liefert das Tool `bedtimeMilligrams` 13 und `exceedsToleranceAtBedtime` false, und die Stundenwerte nach 12:00 gelten ohne weiteres Koffein

### Requirement: Koffein-Schlafhinweis über MCP

`get_caffeine` SHALL in den Hinweisen `exceedsToleranceAtBedtime` liefern: true genau dann, wenn die gerundete Restmenge zur Schlafenszeit über der Toleranz liegt, wie in der App. Die Tool-Beschreibung SHALL die Studienwerte zur Schlafwirkung als Durchschnitt mit Quelle (Gardiner et al. 2023) nennen und persönliche Minutenangaben zum Schlaf untersagen.

#### Scenario: Über der Toleranz nur für den eigenen Tag
- **GIVEN** heute nach 15:00; Nutzer A hat heute 150 mg Koffein um 15:00, Halbwertszeit 5 h, Schlafenszeit 01:00, Toleranz 30 mg; Nutzer B hat 300 mg am selben Tag
- **WHEN** die verbundene App von Nutzer A `get_caffeine` aufruft
- **THEN** liefert das Tool zur Schlafenszeit 38 mg und `exceedsToleranceAtBedtime` true, ohne Werte von Nutzer B

#### Scenario: Gleichstand
- **GIVEN** die gerundete Restmenge zur Schlafenszeit ist gleich der Toleranz
- **WHEN** `get_caffeine` aufgerufen wird
- **THEN** ist `exceedsToleranceAtBedtime` false

### Requirement: Wochenrückschau über MCP

Der MCP-Server SHALL das Lesetool `get_week_review` mit optionalem `weekStart` anbieten: ohne Angabe die letzte abgeschlossene Woche in Europe/Berlin. Ein `weekStart`, der kein Montag ist oder dessen Woche noch nicht abgeschlossen ist, MUST einen Tool-Fehler ergeben. Es MUST Kennzahlen, Tageswerte `days`, Sätze und Version `week-review-v2` wie die App liefern, Cardio ohne Wochenziel, nur aus Daten des angemeldeten Nutzers.

#### Scenario: Letzte Woche
- **GIVEN** Nutzer A hat in der Vorwoche zwei Trainings, Nutzer B eigene Trainings in derselben Woche
- **WHEN** die verbundene App von Nutzer A `get_week_review` ohne Parameter aufruft
- **THEN** liefert es die Vorwoche mit zwei Trainings und ohne Werte von B

#### Scenario: Kein Montag oder laufende Woche
- **GIVEN** ein `weekStart` an einem Mittwoch oder der Montag der laufenden Woche
- **WHEN** die verbundene App `get_week_review` aufruft
- **THEN** antwortet das Tool mit einem Fehler

#### Scenario: Tageswerte der Woche
- **GIVEN** Nutzer A hat in der Vorwoche Trainings am Montag und Mittwoch und keinen Ernährungseintrag, Nutzer B Trainings an anderen Tagen
- **WHEN** die verbundene App von Nutzer A `get_week_review` aufruft
- **THEN** enthält `days` sieben Tage Montag bis Sonntag mit `workouts` 1 am Montag und Mittwoch, sonst 0, und `kilocalories` `null` an jedem Tag

### Requirement: Koffeinverlauf über MCP

Der MCP-Server SHALL das Lese-Tool `get_caffeine_timeline` mit `from`/`through` (Standard: letzte 7 Tage bis heute, höchstens 31 Tage, `through` auch künftig) anbieten. Es MUST je volle Stunde die Hauptlinie und nach jetzt bei geplanten Einträgen `withPlannedMilligrams` liefern, dazu je Tag Tagessumme, Restmenge zur Schlafenszeit und Hinweise sowie Einstellungen und Schätzungshinweis, nur aus Daten des angemeldeten Nutzers.

#### Scenario: Zeitraum
- **GIVEN** Server-Uhr heute 12:00; Nutzer A hat heute 100 mg um 08:00 und 100 mg um 16:00, Nutzer B eigenes Koffein
- **WHEN** die verbundene App von Nutzer A `get_caffeine_timeline` für gestern bis heute aufruft
- **THEN** liefert es 48 Stundenwerte, `withPlannedMilligrams` nur für Stunden nach 12:00, je Tag Tageswerte und keine Werte von Nutzer B

#### Scenario: Ungültiger Zeitraum
- **WHEN** die verbundene App `get_caffeine_timeline` mit mehr als 31 Tagen oder `from` nach `through` aufruft
- **THEN** antwortet das Tool mit einem Fehler

### Requirement: Koffein-Kennzahlen über MCP

`get_caffeine_timeline` SHALL das Feld `summary` mit `averageLevelMilligrams`, `nightsOverTolerance`, `nightsCounted`, `daysNeverZero`, `daysCounted`, `averageDailyTotalMilligrams` und `daysWithCaffeine` liefern, berechnet wie die App für [max(`from`, frühester Koffein-Tag), min(Tag nach `through`, jetzt)); `summary` MUST null sein, wenn das Intervall leer ist, und nur Daten des angemeldeten Nutzers nutzen.

#### Scenario: Kennzahlen über MCP
- **GIVEN** Server-Uhr Mittwoch 12:00; Nutzer A hat Montag 300 mg und Dienstag 100 mg um 08:00, Halbwertszeit 5 h, Schlafenszeit 23:00, Toleranz 30 mg; Nutzer B hat eigenes Koffein
- **WHEN** die verbundene App von Nutzer A `get_caffeine_timeline` von Montag bis Sonntag aufruft
- **THEN** liefert `summary` 48, 1 von 2 Nächten, 1 von 2 Tagen, 200 mg an 2 Tagen und keine Werte von Nutzer B

#### Scenario: Leerer Zeitraum
- **GIVEN** der gewählte Zeitraum liegt vollständig vor dem ersten Koffein-Tag oder in der Zukunft
- **WHEN** die verbundene App `get_caffeine_timeline` aufruft
- **THEN** ist `summary` null

### Requirement: Cardio-Blöcke über MCP

`get_training_plan` und `list_training_plans` SHALL je Plan die Cardio-Blöcke in ihrer Reihenfolge mit ID, Lage, Art, Sportart samt deutschem Namen, Zieldauer, Ziel und Intensitätshinweis liefern. `save_training_plan` SHALL `cardioBlocks` annehmen: Eine Liste MUST alle Blöcke ersetzen, eine bekannte `cardioBlockId` behält den Block und ausgelassene Felder seine Werte; ohne Argument MUST die Blöcke unverändert bleiben. Die Bestätigungsfrage nennt geänderte Blöcke.

#### Scenario: Cardio setzen und lesen
- **GIVEN** Nutzer A hat den Plan „Push“ ohne Cardio-Blöcke, Nutzer B einen eigenen Plan
- **WHEN** die verbundene App von Nutzer A `save_training_plan` für „Push“ mit `cardioBlocks` „vorher, Aufwärmen, Elliptical, 5 min, locker“ aufruft und der Nutzer bestätigt
- **THEN** liefert `get_training_plan` den Block mit dem Namen „Crosstrainer“
- **AND** `get_training_plan` mit der Plan-ID von Nutzer B meldet, dass der Plan nicht gefunden wurde

#### Scenario: Plan ohne Cardio-Argument ändern
- **GIVEN** der Plan „Push“ mit einem Cardio-Block
- **WHEN** die verbundene App `save_training_plan` nur mit einem neuen Namen aufruft
- **THEN** behält der Plan seinen Cardio-Block

### Requirement: Cardio-Blöcke in get_workout

`get_workout` SHALL die Cardio-Blöcke eines Trainings mit Ziel, „erledigt“, Grund (`manual` oder `cardioSession`) und ID der erledigenden Einheit liefern, nach derselben Regel wie die App. Abhaken und Zurücknehmen gehen über `update_workout` und beim Eintragen über `log_workout` (Anforderung „Cardio-Blöcke über MCP abhaken“).

#### Scenario: Erledigt im Training
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und am selben Tag eine Crosstrainer-Einheit von Nutzer A, Nutzer B hat am selben Tag eine Rad-Einheit
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** ist der Block erledigt mit Grund `cardioSession`

#### Scenario: Block per MCP abhaken
- **GIVEN** ein beendetes Training von Nutzer A mit einem offenen Rudergerät-Block ohne Rudergerät-Einheit am Tag
- **WHEN** die verbundene App `update_workout` mit `cardioBlocks` `[{ cardioBlockId, completed: true }]` aufruft und der Nutzer bestätigt
- **THEN** liefert `get_workout` den Block erledigt mit Grund `manual`

### Requirement: Feedback über MCP

Der MCP-Server SHALL das Tool `submit_feedback` mit `category`, `text`, optionalem `area` und `confirmationToken` anbieten. Es MUST vor dem Speichern immer bestätigt werden (Elicitation oder Vorschau mit Token, gebunden an Konto, Art, Bereich und Text) und speichert mit Quelle `mcp` und dem Namen der verbundenen App als Client. Das Tool MUST keine Nutzerdaten selbst anhängen und meldet Erfolg ohne Id.

#### Scenario: Feedback mit Bestätigung
- **GIVEN** eine nur lesend verbundene App ohne Elicitation
- **WHEN** sie `submit_feedback` ohne Token aufruft und danach mit dem Token und identischen Argumenten
- **THEN** speichert der erste Aufruf nichts und liefert Vorschau und Token, der zweite speichert einen Eintrag mit Quelle `mcp` und dem App-Namen als Client und meldet „Feedback gesendet. Danke!“

#### Scenario: Geänderter Text oder fremdes Token
- **GIVEN** ein Token für einen bestimmten Text eines Kontos
- **WHEN** dasselbe Konto mit geändertem Text oder ein anderes Konto mit diesem Token aufruft
- **THEN** wird nichts gespeichert und eine neue Vorschau geliefert

### Requirement: Feedback-Regel für Assistenten

Server-Anweisungen und der Skill `fitness-data-principles` SHALL `submit_feedback` nennen: anbieten, wenn ein Tool scheitert oder der Nutzer ein Problem oder einen Wunsch zu Gainer äußert; den Text vorher zeigen; keine Gesundheitswerte und keine Namen. Die Tabelle „Log and change data“ des Skills MUST das Tool mit Bestätigungspflicht führen und festhalten, dass es auch ohne Schreibrecht gilt.

#### Scenario: Feedback-Regel lesen
- **GIVEN** eine verbundene App mit gültigem Token
- **WHEN** sie die Server-Anweisungen und die `SKILL.md` von `fitness-data-principles` liest
- **THEN** nennen beide `submit_feedback` mit der Regel, und der Test auf existierende Tool-Namen bleibt grün

### Requirement: Pausen in den Cardio-Tools

`list_cardio_sessions` MUST als `durationMinutes` die aktive Dauer ohne Pausen und zusätzlich `pausedMinutes` liefern. `get_cardio_session` MUST als `activeDurationSeconds` die aktive Dauer und zusätzlich `pausedSeconds` und `pauses` (Beginn- und Ende-Offset in Sekunden ab Start) liefern. Die Tool-Beschreibungen MUST „aktive Zeit ohne Pausen“ nennen. Pausen anderer Nutzer MUST NOT erscheinen.

#### Scenario: Einheit mit Pause
- **GIVEN** Nutzer A hat eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20, Nutzer B eine eigene Einheit
- **WHEN** die verbundene App von Nutzer A `list_cardio_sessions` und `get_cardio_session` aufruft
- **THEN** liefert die Liste `durationMinutes` 23 und `pausedMinutes` 2, das Detail `activeDurationSeconds` 1360, `pausedSeconds` 140 und eine Pause
- **AND** die Einheit von Nutzer B erscheint nicht

### Requirement: Puls im Krafttraining über MCP

`get_workout` MUST `averageHeartRateBpm`, `maxHeartRateBpm`, `heartRateRecovery60AverageBpm`, `heartRateSensorName`, `sampleIntervalSeconds` und die Reihe `heartRateBpm` liefern, je Satz `completedAtUtc`, `startHeartRateBpm`, `peakHeartRateBpm`, `heartRateRiseBpm`, `heartRateRecovery60Bpm` und `heartRateNote` (`shortRest`, `noData` oder null), berechnet wie in der App. `get_workout_summary` MUST Ø/Max und je Übung die vier Mittelwerte liefern. Die Beschreibungen MUST die Fenster nennen.

#### Scenario: Training mit Puls
- **GIVEN** Nutzer A hat ein beendetes Training mit Pulsreihe vom Gurt „Polar H10“ und Satzzeiten, Nutzer B ein Training mit anderen Pulswerten
- **WHEN** die verbundene App von Nutzer A `get_workout` und `get_workout_summary` für das Training aufruft
- **THEN** liefern beide die Werte aus Nutzer As Reihe, `heartRateSensorName` „Polar H10“ und je Satz Start, Spitze, Anstieg und Erholung wie in der App
- **AND** ein Satz, nach dem der nächste vor 60 s abgehakt wurde, hat `heartRateRecovery60Bpm` null und `heartRateNote` `shortRest`

#### Scenario: Training ohne Puls
- **GIVEN** ein Training ohne Pulsreihe, dessen Sätze teils Satzzeiten tragen
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** sind die Pulsfelder null und `heartRateBpm` leer, `heartRateNote` ist null, und Sätze mit Satzzeit liefern `completedAtUtc`

#### Scenario: Satz ohne Messwerte
- **GIVEN** ein Training mit Pulsreihe, deren Werte um eine Satzzeit herum fehlen
- **WHEN** die verbundene App `get_workout` aufruft
- **THEN** hat dieser Satz `heartRateNote` `noData` und keine Pulswerte

#### Scenario: Training ändern behält den Puls
- **GIVEN** ein beendetes Training mit Pulsreihe und Satzzeiten
- **WHEN** die verbundene App `update_workout` mit einem korrigierten Gewicht aufruft und der Nutzer bestätigt
- **THEN** behält das Training Reihe, Quelle und die Satzzeiten der behaltenen Sätze

### Requirement: Puls in den Trainings-Skills

Der Skill `fitness-data-principles` MUST bei der Auswertung eines einzelnen Trainings Ø/Max-Puls und je Satz Start, Spitze, Anstieg und Erholung nennen. Der Skill `training-progression-recovery` MUST Pulserholung und Anstieg zwischen Sätzen als Hinweis auf Ermüdung innerhalb einer Einheit nennen, mit dem Vorbehalt, dass beides von Pausenlänge und Quelle abhängt und nur innerhalb derselben Quelle verglichen wird.

#### Scenario: Skills lesen
- **GIVEN** eine verbundene App
- **WHEN** sie die `SKILL.md` von `fitness-data-principles` und `training-progression-recovery` liest
- **THEN** nennen beide die Pulswerte wie beschrieben, und der Test auf existierende Tool-Namen bleibt grün

### Requirement: Gespeicherte Lebensmittel lesen über MCP

Der MCP-Server SHALL `list_saved_foods(query, category, includeArchived, offset, limit)` anbieten: Teiltext in Name oder Marke ohne Groß-/Kleinschreibung und mit ä/ö/ü/ß wie ae/oe/ue/ss, Kategorie, standardmäßig nur aktive, `offset` ab 0 und `limit` 1–100 (Standard 50). Sortiert nach Kategorie-Reihenfolge, dann Name, MUST es `total`, alle Felder des Vertrags und `defaultAmount` nur aus dem Bestand des verbundenen Nutzers liefern.

#### Scenario: Suche mit Umlaut und Blättern
- **GIVEN** Nutzer A hat „Müsli“ und 120 weitere aktive sowie ein archiviertes gespeichertes Lebensmittel, Nutzer B „Müsli Fremd“
- **WHEN** die verbundene App von Nutzer A `list_saved_foods` mit `query = "muesli"` und danach ohne Filter mit `offset = 100` aufruft
- **THEN** liefert die erste Antwort nur „Müsli“ mit `defaultAmount`, die zweite 21 Lebensmittel mit `total` 121
- **AND** mit `includeArchived` zählt das archivierte mit, Lebensmittel von Nutzer B nie

### Requirement: Gespeicherte Lebensmittel schreiben über MCP

Mit Schreibrecht SHALL `save_saved_food` ohne `savedFoodId` ohne Rückfrage anlegen, aus Feldern, `fromBarcode` oder `fromRecentEntryId`; ein schon gespeicherter Barcode ergibt `AlreadySaved` mit dessen ID. Ändern, Wiederherstellen und `archive_saved_food` MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen. Fremde IDs MUST wie unbekannte gelten. Unter Protokoll 13 des Schreibgeräts MUST jedes Schreiben gespeicherter Lebensmittel ablehnen.

#### Scenario: Werkzeugliste gespeicherte Lebensmittel
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `list_saved_foods`, `save_saved_food` und `archive_saved_food`

#### Scenario: Barcode merken
- **GIVEN** Nutzer A hat Barcode 4001234567890 nicht gespeichert, und Open Food Facts kennt „Skyr Natur“
- **WHEN** die verbundene App `save_saved_food` mit `fromBarcode` zweimal aufruft
- **THEN** legt der erste Aufruf „Skyr Natur“ mit Herkunft `OpenFoodFacts` an, und der zweite liefert `AlreadySaved` mit derselben ID ohne Duplikat

#### Scenario: Aus einem Eintrag merken
- **GIVEN** Nutzer A hat gestern „Haferflocken“ mit Quelle „BLS 4.0“ erfasst
- **WHEN** die verbundene App `save_saved_food` mit dessen `recentEntryId` aufruft
- **THEN** entsteht ein gespeichertes Lebensmittel mit Herkunft `Bls` ohne Code und den Werten des Eintrags

#### Scenario: Ändern und Archivieren mit Bestätigung
- **GIVEN** Nutzer A hat „Skyr“ gespeichert, Nutzer B „Quark“
- **WHEN** die verbundene App von Nutzer A „Skyr“ mit `save_saved_food` ändern und mit `archive_saved_food` archivieren will
- **THEN** liefern beide zuerst eine Zusammenfassung mit `confirmationToken` und schreiben erst mit Token
- **AND** mit der ID von „Quark“ meldet das Tool, dass das Lebensmittel nicht gefunden wurde

#### Scenario: App mit Protokoll 12
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 12 registriert
- **WHEN** die verbundene App `save_saved_food` oder `log_food` mit `savedFoodId` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und `log_food` mit einem Barcode speichert weiterhin

### Requirement: Gespeicherte Lebensmittel als Quelle über MCP

`get_food_by_barcode` MUST, abweichend von „Lebensmittel über MCP“, zuerst die eigenen aktiven gespeicherten Lebensmittel prüfen und bei einem Treffer ohne externen Aufruf mit `savedFoodId` und Quelle „Gespeichert“ antworten. `search_foods` SHALL zusätzlich `savedMatches` (bis 5) nach der Regel von `list_saved_foods` liefern, Katalogtreffer und Paging unverändert. `log_food` und `save_saved_meal` MUST `savedFoodId` als Quelle annehmen und Snapshots nach dem Vertrag erzeugen.

#### Scenario: Barcode aus dem eigenen Bestand
- **GIVEN** Nutzer A hat „Skyr“ mit Barcode 4001234567890 gespeichert, und jeder Aufruf von Open Food Facts gilt als Fehler
- **WHEN** die verbundene App `get_food_by_barcode` mit diesem Barcode aufruft
- **THEN** liefert das Tool „Skyr“ mit `savedFoodId` und Quelle „Gespeichert“, ohne Open Food Facts aufzurufen

#### Scenario: Suche mit gespeicherten Treffern
- **GIVEN** Nutzer A hat „Skyr Natur“ gespeichert
- **WHEN** die verbundene App `search_foods` mit „skyr“ aufruft
- **THEN** enthält `savedMatches` „Skyr Natur“, und die Katalogtreffer folgen unverändert

#### Scenario: Eintrag aus gespeichertem Lebensmittel
- **GIVEN** Nutzer A hat das eigene Lebensmittel „Protein-Shake“ mit der Portion „1 Shake“ 330 g gespeichert
- **WHEN** die verbundene App `log_food` mit dessen `savedFoodId` ohne Menge und danach `save_saved_meal` mit einem Bestandteil aus derselben ID aufruft
- **THEN** steht „Protein-Shake“ mit 330 g, 1 Stück und Quelle „Eigenes Lebensmittel“ im Tagebuch, und das Gericht enthält denselben Snapshot

### Requirement: Energie je Einheit in den Trainings-Tools

`get_workout`, `list_workouts` und `get_workout_summary` MUST `energyKcal` und `energyMethod` liefern, `get_cardio_session` und `list_cardio_sessions` zusätzlich zu `energyKcal` die `energyMethod`; ohne Energie beide null. Die Beschreibungen MUST sagen, dass es aktive Energie über dem Grundumsatz ist, `met` aus Dauer und Körpergewicht geschätzt ist, Schätzungen unsicher sind und Uhr- und exportierte Werte schon in der Tagesaktivität stecken und nie addiert werden.

#### Scenario: Eigenes Training mit Energie
- **GIVEN** Nutzer A hat ein Krafttraining mit 200 kcal Methode `met`, Nutzer B eines ohne Energie
- **WHEN** die verbundene App von A `get_workout` und `list_workouts` aufruft
- **THEN** liefern beide 200 und `met`, und B sieht weder das Training noch die Werte von A

#### Scenario: Cardio mit Herkunft der Energie
- **GIVEN** eine aus Apple Health importierte Einheit mit 412 kcal
- **WHEN** die App `get_cardio_session` aufruft
- **THEN** liefert sie 412 und `imported`

### Requirement: Energie beim Eintragen über MCP

`log_workout` MUST die Energie des Trainings wie die App schätzen, mit Profil und dem jüngsten Check-in-Gewicht am oder vor dem lokalen Starttag (Europe/Berlin). `update_workout` MUST eine Schätzung oder fehlende Energie neu rechnen und eine Energie mit Methode `watch` behalten.

#### Scenario: Training per MCP eintragen
- **GIVEN** Nutzer A, Mann, 35 Jahre, 180 cm, Check-in 80 kg
- **WHEN** die App `log_workout` mit 58 Minuten aufruft
- **THEN** hat das Training 200 kcal mit Methode `met`

#### Scenario: Korrektur rechnet neu
- **GIVEN** ein Training von A mit Methode `met` und danach ein neues Check-in mit 90 kg am selben Tag
- **WHEN** A es mit `update_workout` korrigiert und bestätigt
- **THEN** rechnet der Server die Energie mit 90 kg neu

#### Scenario: Ohne Gewicht
- **GIVEN** ein Nutzer ohne Check-in-Gewicht
- **WHEN** die App `log_workout` aufruft
- **THEN** sind `energyKcal` und `energyMethod` null

### Requirement: Einzeln an Strava senden über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` eine eigene, aufgezeichnete oder nachgetragene Cardio-Einheit wie „An Strava senden“ der App anstoßen, unabhängig vom Schalter der Art. Der Versand MUST bestätigt werden („Bestätigung vor Ändern und Löschen“). Wie in der App MUST nur eine Einheit ohne Export oder mit fehlgeschlagenem gesendet werden, sonst endet der Aufruf als `Unchanged`. Fremde Einheiten MUST wie unbekannte gelten. Fehler MUST eigene Meldungen ohne Strava-Texte sein.

#### Scenario: Senden mit Bestätigung
- **GIVEN** Nutzer A hat Strava verbunden und eine in Gainer aufgezeichnete Cardio-Einheit ohne Export
- **WHEN** die verbundene App mit Schreibrecht `send_cardio_session_to_strava` ohne Token aufruft
- **THEN** liefert das Tool eine Vorschau mit Sportart, Tag, Uhrzeit und Dauer, dem Hinweis auf den Drittanbieter und einem Bestätigungstoken und legt keinen Export an
- **AND** der Aufruf mit Token legt genau einen Export `Pending` an, und ein zweiter Aufruf mit demselben Token liefert `Unchanged` mit `Pending` und legt keinen zweiten an

#### Scenario: Importierte Einheit
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Cardio-Einheit
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** meldet das Tool, dass das aufzeichnende Gerät sie selbst an Strava sendet, ohne Token und ohne Export

#### Scenario: Schon gesendet oder unterwegs
- **GIVEN** der Export einer Einheit von Nutzer A ist `Pending`, `Processing` oder `Completed` mit Aktivitäts-ID
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** liefert das Tool `Unchanged` mit dem Stand, bei `Completed` mit der Aktivitäts-ID, ohne Token und ohne weiteren Upload

#### Scenario: Fehlgeschlagener Export
- **GIVEN** der Export einer Einheit von Nutzer A ist `Failed`
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** verlangt das Tool eine Bestätigung und ändert den Export nicht
- **AND** der Aufruf mit Token setzt denselben Export wie die App auf `Pending` zurück, ohne einen zweiten anzulegen
- **AND** hat Strava das Anlegen einer nachgetragenen Einheit nicht bestätigt (`strava_unconfirmed`), bittet die Vorschau, zuerst in Strava nachzusehen, ob die Aktivität schon da ist

#### Scenario: Ohne Verbindung
- **GIVEN** der Server ist für Strava eingerichtet, aber Nutzer A hat Strava nicht verbunden oder muss es neu verbinden
- **WHEN** die verbundene App `send_cardio_session_to_strava` aufruft
- **THEN** meldet das Tool, dass der Nutzer Strava in der Gainer-App verbindet, und legt keinen Export an

#### Scenario: Strava auf dem Server nicht verfügbar
- **GIVEN** der Server ist für Strava nicht eingerichtet, und Nutzer A hat Strava verbunden oder nicht
- **WHEN** die verbundene App `send_cardio_session_to_strava` aufruft
- **THEN** meldet das Tool, dass Strava gerade nicht verfügbar ist und der Nutzer es in der Gainer-App prüfen kann, und legt keinen Export an

#### Scenario: Fremde Einheit und lesende Verbindung
- **GIVEN** Nutzer B hat eine Cardio-Einheit
- **WHEN** die verbundene App von Nutzer A `send_cardio_session_to_strava` mit dieser Einheit aufruft
- **THEN** meldet das Tool, dass die Einheit nicht gefunden wurde, und für Nutzer B entsteht kein Export
- **AND** eine nur lesend verbundene App findet das Tool nicht in `tools/list`

### Requirement: Prüfreihenfolge beim Senden an Strava über MCP

Mit Schreibrecht SHALL `send_cardio_session_to_strava` in dieser Reihenfolge prüfen: Strava auf dem Server eingerichtet, Strava verbunden, Verbindung gültig (keine Neuverbindung nötig), Einheit gefunden, nicht importiert, Stand des Exports. Das Tool MUST die erste nicht erfüllte Bedingung melden; jedes Szenario zum Senden setzt die davor geprüften Bedingungen als erfüllt voraus.

#### Scenario: Neuverbindung vor Exportstand
- **GIVEN** der Server ist für Strava eingerichtet, Nutzer A muss Strava neu verbinden, und seine Einheit hat einen fehlgeschlagenen Export
- **WHEN** die verbundene App `send_cardio_session_to_strava` dafür aufruft
- **THEN** meldet das Tool, dass der Nutzer Strava in der Gainer-App neu verbindet, ohne Token und ohne den Export zu ändern

### Requirement: Strava-Stand einer Cardio-Einheit über MCP

`get_cardio_session` SHALL wie die Detailansicht der App den Strava-Stand der Einheit als `strava` mit `status` (`Pending`, `Processing`, `Completed`, `Failed`) und `activityId` liefern, bei `Failed` zusätzlich den Grund als `errorCode`. Ohne Strava-Verbindung oder ohne angestoßenen Export MUST `strava` null sein. `list_cardio_sessions` liefert das Feld nicht. Exporte anderer Nutzer MUST NOT erscheinen.

#### Scenario: Stand nach dem Senden
- **GIVEN** Nutzer A hat eine Einheit mit `send_cardio_session_to_strava` gesendet
- **WHEN** die verbundene App `get_cardio_session` vor dem Upload, während Strava ihn verarbeitet, und danach aufruft
- **THEN** ist `strava.status` zuerst `Pending`, dann `Processing` und danach `Completed` mit `activityId`

#### Scenario: Fehlgeschlagener Export
- **GIVEN** Strava hat die Datei eines Exports von Nutzer A abgelehnt
- **WHEN** die verbundene App `get_cardio_session` dafür aufruft
- **THEN** ist `strava.status` `Failed` mit `errorCode` `strava_upload_error`
- **AND** hat Strava das Anlegen einer nachgetragenen Einheit nicht bestätigt, lautet der `errorCode` `strava_unconfirmed`

#### Scenario: Ohne Verbindung
- **GIVEN** Nutzer B hat Strava nicht verbunden
- **WHEN** die verbundene App von Nutzer B `get_cardio_session` für eine eigene Einheit aufruft
- **THEN** ist `strava` null

### Requirement: Aktivitätsausgleich in den Ernährungs-Tools

`get_nutrition_days` MUST in `AppliedTarget` kcal und Kohlenhydrate einschließlich Aktivitätsausgleich liefern und bei eingeschaltetem Ausgleich `AppliedTarget.ActivityAdjustment` mit Status, Ausgleich, Bezugstag, aktiver Energie, Mittel, Anzahl der Tage, Anrechnung in Prozent und `limited`; bei `off` fehlt es. `get_nutrition_averages` und `get_week_review` MUST das Tagesziel mit Ausgleich nutzen, `get_nutrition_targets` MUST `activityAdjustment` je Version liefern.

#### Scenario: Ziel mit Ausgleich
- **GIVEN** Nutzer A hat den Ausgleich an, Ruhetag-Ziel 2.730 kcal mit 350 g Kohlenhydraten, gestern 1.150 kcal aktive Energie und ein Mittel von 630 kcal aus 12 Ruhetagen; Nutzer B hat andere Tage
- **WHEN** die verbundene App von Nutzer A `get_nutrition_days` für heute aufruft
- **THEN** nennt `AppliedTarget` 3.120 kcal und 447 g Kohlenhydrate und `ActivityAdjustment` den Status Applied, +390 kcal, gestern als Bezugstag, 1.150 kcal, 630 kcal aus 12 Tagen und 75 %, wie die Tageskarte der App, ohne Daten von B

#### Scenario: Ausgleich aus
- **GIVEN** der Ausgleich der gültigen Version ist aus
- **WHEN** die verbundene App `get_nutrition_days` aufruft
- **THEN** fehlt `ActivityAdjustment`, und `AppliedTarget` ist das Ziel der Tagesart

#### Scenario: Zielversionen lesen
- **WHEN** die verbundene App `get_nutrition_targets` aufruft
- **THEN** enthält jede Version `activityAdjustment` (true oder false)

### Requirement: Aktivitätsausgleich über MCP setzen

`set_nutrition_targets` MUST `activityAdjustment` optional annehmen; ohne Angabe ist der Ausgleich der neuen Version aus. Mit eingeschaltetem Ausgleich MUST das Tool ein Schreibgerät auf dem Sync-Protokoll verlangen, das den Ausgleich kennt (heute 16), sonst mit dem Hinweis ablehnen, die App zu aktualisieren. `apply_calculated_nutrition_targets` MUST die Einstellung der heute gültigen Version übernehmen.

#### Scenario: Einschalten über MCP
- **GIVEN** das Schreibgerät von Nutzer A ist mit dem aktuellen Protokoll registriert
- **WHEN** die verbundene App `set_nutrition_targets` mit `activityAdjustment: true` und nach Zustimmung mit dem Bestätigungstoken aufruft
- **THEN** legt sie eine Version ab heute mit Ausgleich an, und `get_nutrition_targets` liefert sie mit `activityAdjustment` true

#### Scenario: Älteres Schreibgerät
- **GIVEN** das Schreibgerät von Nutzer A ist mit dem Protokoll davor registriert
- **WHEN** die verbundene App `set_nutrition_targets` mit `activityAdjustment: true` und Bestätigungstoken aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und speichert kein Ziel; ohne `activityAdjustment` speichert es das Ziel mit Ausgleich aus

### Requirement: Nur den Aktivitätsausgleich über MCP ändern

Gibt `set_nutrition_targets` dieselben Werte (kcal, Makros, Ruhetag, Ballaststoffe, Salz) wie ein an diesem Tag gültiges berechnetes Ziel an, MUST das Ziel wie im Ziel-Editor der App berechnet bleiben, und nur der Schalter ändert sich. Die Bestätigung MUST nennen, wenn der Ausgleich der laufenden Version dadurch ausgeht. Gleicht auch der Schalter, MUST das Tool nichts speichern und `Unchanged` melden.

#### Scenario: Nur den Schalter eines berechneten Ziels ändern
- **GIVEN** Nutzer A hat ab heute ein berechnetes Ziel mit Ausgleich an
- **WHEN** die verbundene App `set_nutrition_targets` mit denselben Werten ohne `activityAdjustment` aufruft
- **THEN** nennt die Bestätigung „Aktivitätsausgleich aus.“ und „Das berechnete Ziel bleibt berechnet.“, und nach Zustimmung gilt ab heute das berechnete Ziel mit Herleitung und Körperziel, aber ohne Ausgleich; mit einem geänderten Wert wird es ein manuelles Ziel

#### Scenario: Schalter und Werte unverändert
- **GIVEN** Nutzer A hat seit 20 Tagen ein berechnetes Ziel und hat heute über `set_nutrition_targets` mit denselben Werten den Ausgleich eingeschaltet
- **WHEN** die verbundene App denselben Aufruf wiederholt
- **THEN** meldet das Tool `Unchanged` ohne neue Version, `recalculationHint` nennt weiter 20 Tage ab dem ersten Tag der Berechnung, und das Ziel von Nutzer B bleibt unverändert

### Requirement: Dehnen & Mobilität über MCP schreiben

`log_workout` und `update_workout` SHALL mit dem Argument `mobilityEntries` den Block „Dehnen & Mobilität“ eines beendeten Trainings nach den Regeln der App schreiben: höchstens 50 Einträge aus dem Mobilitätskatalog in Reihenfolge, Dauer 5 bis 1800 s, „je Seite“ aus dem Katalog. Bei `update_workout` MUST eine Liste alle Einträge ersetzen, eine leere Liste sie entfernen und ein fehlendes Argument sie behalten; ein Eintrag mit `mobilityEntryId` behält seine ID.

#### Scenario: Eintragen
- **GIVEN** im Mobilitätskatalog eine Dehnung mit „je Seite“ und eine Mobilitätsübung ohne
- **WHEN** die verbundene App von Nutzer A `log_workout` mit `mobilityEntries` erst 60 s für die Dehnung, dann 30 s für die Mobilitätsübung aufruft
- **THEN** zeigt das Ergebnis wie `get_workout` beide Einträge in dieser Reihenfolge mit Name, Dauer und „je Seite“ bei der Dehnung sowie die Gesamtdauer 150 s
- **AND** die Trainings von Nutzer B bleiben unverändert

#### Scenario: Ersetzen und leeren
- **GIVEN** ein beendetes Training von Nutzer A mit zwei Mobilitätseinträgen
- **WHEN** die verbundene App `update_workout` nur mit einem neuen Titel aufruft und der Nutzer bestätigt
- **THEN** behält das Training beide Einträge mit ihren IDs
- **AND** mit `mobilityEntries` `[]` nennt die Bestätigungsfrage die entfernten Einträge, und nach Bestätigung hat das Training keine Mobilitätseinträge mehr

#### Scenario: Unbekannte Katalog-ID oder zu viele Einträge
- **GIVEN** ein beendetes Training von Nutzer A
- **WHEN** die verbundene App `update_workout` mit einer Katalog-ID aufruft, die es im Mobilitätskatalog nicht gibt, oder mit 51 Einträgen
- **THEN** meldet das Tool einen Fehler, der die unbekannte ID beziehungsweise die Grenze von 50 nennt, und ändert nichts

### Requirement: Cardio-Blöcke über MCP abhaken

`log_workout` mit Plan SHALL dessen Cardio-Blöcke mit neuen IDs übernehmen wie ein in der App aus dem Plan gestartetes Training und die in `completedCardioBlockIds` genannten Plan-Blöcke abhaken. `update_workout` SHALL mit `cardioBlocks` den Haken genannter Blöcke von Hand setzen oder zurücknehmen; andere bleiben. Ein durch eine Cardio-Einheit erledigter Block MUST erledigt bleiben. Blöcke anlegen oder entfernen geht nur über den Plan.

#### Scenario: Mit Plan eintragen und abhaken
- **GIVEN** Nutzer A hat den Plan „Push“ mit dem Block „Crosstrainer · 5 min vorher“ und am Tag keine Crosstrainer-Einheit
- **WHEN** die verbundene App `log_workout` mit „Push“ und der Block-ID aus `get_training_plan` in `completedCardioBlockIds` aufruft
- **THEN** hat das Training den Block mit neuer ID, erledigt mit Grund `manual`
- **AND** ohne `completedCardioBlockIds` ist der Block offen, mit einer Crosstrainer-Einheit von Nutzer A am Tag erledigt mit Grund `cardioSession`

#### Scenario: Haken zurücknehmen
- **GIVEN** ein beendetes Training von Nutzer A mit einem von Hand abgehakten Block
- **WHEN** die verbundene App `update_workout` mit `cardioBlocks` `[{ cardioBlockId, completed: false }]` aufruft
- **THEN** nennt die Bestätigungsfrage Sportart und Zieldauer des Blocks, und nach Bestätigung ist der Block offen

#### Scenario: Durch eine Cardio-Einheit erledigt
- **GIVEN** ein Training von Nutzer A mit einem Crosstrainer-Block und eine Crosstrainer-Einheit von Nutzer A am selben Tag
- **WHEN** die verbundene App `update_workout` mit `completed: false` für diesen Block aufruft
- **THEN** meldet das Tool, dass der Block durch die Cardio-Einheit vom Tag des Trainings erledigt ist, und ändert nichts

#### Scenario: Ungültige Block-IDs und fremde Trainings
- **GIVEN** Nutzer A mit einem Training und dem Plan „Push“, Nutzer B mit einem Training mit Cardio-Block
- **WHEN** die verbundene App von Nutzer A `update_workout` mit einer Block-ID aufruft, die das Training nicht hat, `log_workout` mit `completedCardioBlockIds` ohne Plan oder mit einer ID, die nicht zu „Push“ gehört, oder `update_workout` für das Training von Nutzer B
- **THEN** meldet das Tool jeweils einen Fehler und ändert nichts, und das Training von Nutzer B bleibt unverändert

### Requirement: Teilen-Links über den Connector

Der MCP-Server SHALL `create_share_link`, `list_share_links` und `revoke_share_link` anbieten, nur für Links des verbundenen Kontos. `create_share_link` MUST ohne gültiges Bestätigungstoken nur eine Zusammenfassung (Art, Titel, Enthalten, Ausgeblendet, Gültig bis, öffentlich für alle mit dem Link) samt Token liefern; erst mit Token entsteht der Link und das Ergebnis nennt einmalig die absolute Adresse. `revoke_share_link` MUST bestätigt werden. Ohne Schreibrecht fehlen beide Schreib-Tools.

#### Scenario: Erstellen eines Links braucht Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat das beendete Training „Push A“
- **WHEN** der Assistent `create_share_link` ohne Token aufruft
- **THEN** entsteht kein Link und das Ergebnis nennt die Zusammenfassung und ein Bestätigungstoken
- **AND** erst der Aufruf mit denselben Argumenten und dem Token erstellt den Link und liefert die Adresse `https://<server>/s/<token>`

#### Scenario: Fremde Links
- **GIVEN** Nutzer A hat einen Link, Nutzer B ist verbunden
- **WHEN** der Assistent von Nutzer B `list_share_links` aufruft, `revoke_share_link` mit der Id des Links von A versucht und `create_share_link` für ein Training von A versucht
- **THEN** enthält die Liste den Link nicht, das Beenden meldet „nicht gefunden“ und der Link von A bleibt gültig, und für das fremde Training entsteht kein Link

#### Scenario: Ohne Schreibrecht
- **GIVEN** der Assistent ist nur lesend verbunden
- **WHEN** er die Tools auflistet
- **THEN** fehlen `create_share_link` und `revoke_share_link`, und `list_share_links` ist vorhanden

### Requirement: Cardio-Einheiten über MCP ändern und löschen

Mit Schreibrecht SHALL `update_cardio_session` Distanz, Ø-Leistung, Energie und Notiz einer eigenen Cardio-Einheit wie die Detailansicht der App ändern, mit denselben Grenzen; ausgelassene Werte bleiben, `clear` leert sie. Eine Ø-Leistung MUST bei Sportarten ohne Leistung ein Tool-Fehler sein. `delete_cardio_session` SHALL eine eigene Einheit löschen. Beide MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen; fremde Einheiten MUST wie unbekannte gelten.

#### Scenario: Wert ändern mit Bestätigung
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Laufeinheit mit Pulsreihe, Phasen, Pause und der Notiz „Locker“, und der Client unterstützt kein MRTR
- **WHEN** die verbundene App `update_cardio_session` mit `distanceKm` 6 ohne Token aufruft
- **THEN** bleibt die Einheit unverändert, und das Ergebnis nennt eine Vorschau mit Sportart, Datum, Startzeit und der Distanz alt → neu sowie ein Bestätigungstoken
- **AND** der Aufruf mit denselben Argumenten und dem Token speichert 6 km, und `get_cardio_session` zeigt danach 6 km mit unveränderter Pulsreihe, Herkunft, Phasen, Pause und Notiz

#### Scenario: Wert leeren
- **GIVEN** die Einheit von Nutzer A hat die Notiz „Locker“
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["notes"]` aufruft und der Nutzer bestätigt
- **THEN** hat die Einheit keine Notiz
- **AND** ein weiterer Aufruf mit `clear` `["notes"]` oder mit einer leeren `notes` endet als `Unchanged` ohne Rückfrage

#### Scenario: Ø-Leistung bei Laufen abgelehnt
- **GIVEN** Nutzer A hat eine Laufeinheit
- **WHEN** die verbundene App `update_cardio_session` mit `averagePowerWatts` 200 oder mit `distanceKm` 1001 aufruft
- **THEN** ergibt der erste Aufruf den Tool-Fehler „Diese Sportart hat keine Ø-Leistung.“ und der zweite einen Tool-Fehler mit der Grenze 1000, ohne Token und ohne Änderung

#### Scenario: Löschen mit Bestätigung
- **GIVEN** Nutzer A hat eine aus Apple Health importierte Einheit
- **WHEN** die verbundene App `delete_cardio_session` ohne Token aufruft
- **THEN** bleibt die Einheit erhalten, und die Vorschau nennt Sportart, Datum, Startzeit und Dauer, dass sie aus Gainer verschwindet und nicht erneut importiert wird, und dass eine an Strava gesendete Aktivität dort bestehen bleibt
- **AND** der Aufruf mit dem Token löscht sie, `list_cardio_sessions` enthält sie nicht mehr, und der Änderungsfeed meldet die Löschung ohne Ursprungsmutation

#### Scenario: Fremde Einheit
- **GIVEN** Nutzer A hat eine Cardio-Einheit und für deren Änderung und Löschung je ein Bestätigungstoken erhalten
- **WHEN** die verbundene App von Nutzer B `update_cardio_session` oder `delete_cardio_session` mit der ID dieser Einheit aufruft, auch mit den Tokens von Nutzer A
- **THEN** meldet das Tool, dass die Einheit nicht gefunden wurde, und die Einheit von Nutzer A bleibt unverändert
- **AND** eine Verbindung ohne Schreibrecht sieht beide Tools nicht

### Requirement: Energie beim Ändern einer Cardio-Einheit über MCP

`update_cardio_session` MUST eine angegebene Energie mit Methode `manual` speichern; eine Energie gleich der gespeicherten MUST deren Methode behalten. `clear` mit `energyKcal` MUST die Schätzung wiederherstellen, ohne Körpergewicht fehlt die Energie. Nach jeder Änderung MUST der Server eine Schätzung wie die App neu rechnen (Sportart, aktive Dauer, Distanz, Ø-Leistung, Puls, Körperwerte am Starttag); `manual`, `watch` und `imported` bleiben.

#### Scenario: Energie von Hand
- **GIVEN** Nutzer A hat eine Laufeinheit mit geschätzter Energie
- **WHEN** die verbundene App `update_cardio_session` mit `energyKcal` 300 aufruft und der Nutzer bestätigt
- **THEN** liefert `get_cardio_session` 300 kcal mit `energyMethod` `manual`

#### Scenario: Schätzung wiederherstellen und neu rechnen
- **GIVEN** eine Laufeinheit von 30 Minuten ohne Distanz mit 300 kcal von Hand und ein Check-in von 80 kg ohne Profilangaben
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["energyKcal"]` aufruft und der Nutzer bestätigt
- **THEN** hat die Einheit 332 kcal mit Methode `met`
- **AND** nach `distanceKm` 6 mit Bestätigung hat sie 482 kcal mit Methode `speed`

#### Scenario: Ohne Körpergewicht
- **GIVEN** eine Einheit mit 300 kcal von Hand, an oder vor deren Starttag der Nutzer kein Check-in-Gewicht hat
- **WHEN** die verbundene App `update_cardio_session` mit `clear` `["energyKcal"]` aufruft und der Nutzer bestätigt
- **THEN** liefert `get_cardio_session` `energyKcal` und `energyMethod` als null, nicht als 0

#### Scenario: Energie der Uhr bleibt
- **GIVEN** eine Einheit mit 412 kcal und Methode `watch`
- **WHEN** die verbundene App ihre Distanz mit `update_cardio_session` ändert und der Nutzer bestätigt
- **THEN** bleibt die Energie bei 412 kcal mit Methode `watch`

### Requirement: Teilen-Links für Woche und Monat über den Connector

`create_share_link` SHALL neben `workout` und `day` die Arten `week` (mit `date` als Montag einer abgeschlossenen Woche) und `month` (mit `date` als Erstem eines abgeschlossenen Monats) annehmen, mit denselben Regeln und Fehlern wie die REST-API und der Bestätigung vor dem Veröffentlichen. Die Zusammenfassung MUST die Art „Woche“ bzw. „Monat“ nennen. Ein Zeitraum nur mit Daten eines anderen Kontos MUST als leer gelten.

#### Scenario: Woche teilen mit Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat in der Woche ab 30. November 2026 trainiert
- **WHEN** der Assistent `create_share_link` mit `kind = week` und `date = 2026-11-30` zuerst ohne und dann mit dem Token aufruft
- **THEN** nennt der erste Aufruf die Art „Woche“ und ein Token ohne Link, und erst der zweite erstellt den Link

#### Scenario: Monat eines anderen Kontos
- **GIVEN** nur Nutzer A hat im November 2026 Daten, Nutzer B ist verbunden
- **WHEN** der Assistent von Nutzer B `create_share_link` mit `kind = month` und `date = 2026-11-01` aufruft
- **THEN** entsteht kein Link und das Ergebnis meldet, dass der Zeitraum nichts zu teilen hat

### Requirement: Strecke über MCP

`get_cardio_session` MUST `hasTrack`, `elevationGainM`, `elevationLossM`, `splits`, `bestEfforts` mit `isPersonalBest` und `routeSummary` (`pointCount`, `isLoop` bei Start-Ziel-Abstand unter 200 m, `startToFinishMeters`, `maxDistanceFromStartMeters`) liefern, `list_cardio_sessions` `hasTrack` und `elevationGainM`. Strecken und Splits anderer Nutzer MUST NOT erscheinen.

#### Scenario: Lauf mit Strecke
- **GIVEN** Nutzer A hat einen Lauf mit hochgeladener Strecke über 5,2 km, Nutzer B einen eigenen Lauf mit Strecke
- **WHEN** die verbundene App von Nutzer A `list_cardio_sessions` und `get_cardio_session` ohne `includeTrack` aufruft
- **THEN** liefert die Liste `hasTrack` und `elevationGainM`, das Detail Splits, Höhe, Bestzeiten und `routeSummary`, aber kein Feld `track`
- **AND** weder Strecke noch Splits von Nutzer B erscheinen

#### Scenario: Strecke noch nicht hochgeladen
- **GIVEN** ein Lauf mit `trackRecorded`, dessen Strecke noch nicht auf dem Server liegt
- **WHEN** die verbundene App `get_cardio_session` aufruft
- **THEN** ist `hasTrack` true, Splits und Höhe sind da, und `routeSummary` ist null

### Requirement: Koordinaten nur auf Anfrage

Koordinaten MUST `get_cardio_session` nur mit `includeTrack: true` liefern, als `track` mit höchstens 1.000 Punkten `[offsetSeconds, latitude, longitude, altitudeM]`, vereinfacht wie die Fixture `gps-track.json` festlegt. Die Tool-Beschreibung und `GainerMcpGuidance.Instructions` MUST sagen, dass Koordinaten nur auf Frage nach der Route angefordert werden.

#### Scenario: Koordinaten angefragt
- **GIVEN** ein Lauf mit 4 800 Streckenpunkten
- **WHEN** die verbundene App `get_cardio_session` mit `includeTrack: true` aufruft
- **THEN** enthält `track` höchstens 1.000 Punkte mit Offset in Sekunden, Breite, Länge und Höhe

### Requirement: Distanz einer Einheit mit Strecke über MCP

`update_cardio_session` MUST die Distanz einer Einheit mit `hasTrack` weder ändern noch leeren, wie die App und die Server-Validierung; der Aufruf MUST als Tool-Fehler ohne Bestätigungs-Token enden. Andere Korrekturen (Notiz, Energie) MUST weiter möglich sein, und ihr Ergebnis MUST wie `get_cardio_session` Bestzeiten und `routeSummary` enthalten, ohne `track`.

#### Scenario: Distanz eines Laufs mit Strecke
- **GIVEN** ein Lauf mit Strecke über 5,2 km
- **WHEN** die verbundene App `update_cardio_session` mit `distanceKm: 6` oder `clear: ["distanceKm"]` aufruft
- **THEN** meldet das Tool einen Fehler ohne Token, und die Distanz bleibt 5,2 km

#### Scenario: Notiz eines Laufs mit Strecke
- **GIVEN** ein Lauf mit hochgeladener Strecke
- **WHEN** die verbundene App die Notiz mit `update_cardio_session` bestätigt ändert
- **THEN** enthält das Ergebnis `hasTrack`, Bestzeiten und `routeSummary`, aber kein Feld `track`

### Requirement: Cardio über MCP nachtragen

Mit Schreibrecht SHALL `log_cardio_session` eine beendete Cardio-Einheit mit `source` `manual` und dem Namen der verbundenen App als `sourceName` anlegen: Sportart, Tag (heute bis 30 Tage zurück), Startzeit, Dauer (1–1440 min, Ende nicht in der Zukunft), optional Distanz, Energie, Ø-Puls und Notiz. Überschneidet sie sich zu mindestens 50 % der kürzeren Dauer mit einer gespeicherten Einheit, MUST das Tool ablehnen, die vorhandene nennen und auf `update_cardio_session` verweisen.

#### Scenario: Lauf nachtragen
- **GIVEN** Nutzer A hat gestern um 18:00 keine Cardio-Einheit, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `log_cardio_session` mit Laufen, gestern, 18:00, 30 min und 5 km aufruft
- **THEN** gibt es genau eine neue Einheit mit `source` `manual`, leerer Pulsreihe und dem App-Namen als `sourceName`, das Ergebnis hat die Form von `get_cardio_session`
- **AND** Nutzer B sieht sie in `list_cardio_sessions` nicht

#### Scenario: Wiederholter Aufruf
- **GIVEN** die verbundene App hat gerade den Lauf von gestern 18:00 nachgetragen
- **WHEN** sie denselben Aufruf innerhalb von 2 Minuten wiederholt
- **THEN** liefert das Tool `AlreadyDone` und es bleibt bei einer Einheit

#### Scenario: Überschneidung mit vorhandener Einheit
- **GIVEN** eine aus Apple Health importierte Laufeinheit von gestern 18:00 bis 18:30
- **WHEN** die App eine Einheit von 18:15 bis 18:45 nachträgt (50 % der kürzeren Dauer gemeinsam)
- **THEN** lehnt das Tool ab, nennt Sportart, Start, Dauer und Herkunft der vorhandenen Einheit und verweist auf `update_cardio_session`, und es entsteht keine Einheit
- **AND** eine Einheit von 18:18 bis 18:48 (40 % gemeinsam) legt es an

#### Scenario: Ungültige Werte
- **GIVEN** die verbundene App hat Schreibrecht
- **WHEN** sie eine unbekannte Sportart, 0 oder 1441 Minuten, einen Tag vor mehr als 30 Tagen, ein Ende in der Zukunft, 1001 km, 20 001 kcal oder Ø-Puls 251 sendet
- **THEN** lehnt das Tool mit einer Fehlermeldung ab und speichert nichts

#### Scenario: Ohne Schreibrecht
- **GIVEN** eine verbundene App ohne Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlt `log_cardio_session`

### Requirement: Energie beim Nachtragen über MCP

Mit `energyKcal` MUST die nachgetragene Einheit die Methode `manual` haben. Ohne Angabe MUST der Server die Energie mit `UnitEnergy` (#820) aus Sportart, Dauer, Distanz und dem Körpergewicht am Tag schätzen: `speed` bei Gehen oder Laufen im gültigen Tempobereich, sonst `met`; ein Ø-Puls allein ergibt keine Methode `heartRate`. Ohne Körpergewicht MUST Energie und Methode leer bleiben. Die Antwort nennt die Herkunft wie die App.

#### Scenario: Geschätzte Energie
- **GIVEN** Nutzer A hat einen Check-in mit 80 kg
- **WHEN** die App einen Lauf mit 5 km in 30 min (167 m/min) und eine Crosstrainer-Einheit ohne Energie nachträgt
- **THEN** hat der Lauf `energyMethod` `speed` und die Antwort nennt „aus Tempo geschätzt“, die Crosstrainer-Einheit `met` mit „aus Dauer und Gewicht geschätzt“

#### Scenario: Energie von Hand
- **GIVEN** Nutzer A hat einen Check-in mit Gewicht
- **WHEN** die App einen Lauf mit `energyKcal` 350 nachträgt
- **THEN** hat er 350 kcal mit `energyMethod` `manual`

#### Scenario: Ohne Körpergewicht
- **GIVEN** Nutzer A hat keinen Check-in mit Gewicht
- **WHEN** die App einen Lauf ohne Energie nachträgt
- **THEN** sind `energyKcal` und `energyMethod` leer, nicht 0

### Requirement: Intervall-Vorlagen lesen über MCP

Der MCP-Server SHALL `list_cardio_templates` anbieten: lesend, nur eigene Vorlagen, mitgelieferte zuerst mit `builtIn = true` und fester ID, dann eigene in der App-Reihenfolge. Je Vorlage `templateId`, `name`, `builtIn`, `version` (nur eigene), `totalSeconds`, `needsZones` und Phasen mit `name`, `durationSeconds`, `target` (`None`, `Zone`, `Bpm`), `zone` bzw. `lowBpm`/`highBpm`; dazu `ownCount`, `maxOwn` und `zonesAvailable`. Zonen MUST Nummern bleiben, nie bpm.

#### Scenario: Liste mit eigenen Vorlagen
- **GIVEN** Nutzer A hat „B-Programm“ vor „A-Programm“ angelegt, Nutzer B hat „Fremd“
- **WHEN** die verbundene App von Nutzer A `list_cardio_templates` aufruft
- **THEN** liefert sie „Zone 2 – 30 min“ und „4×4 (Norwegisch)“ mit `builtIn = true` und denselben Phasen wie die App, danach „B-Programm“ und „A-Programm“ mit Version, `ownCount = 2`, `maxOwn = 50`, ohne „Fremd“

#### Scenario: Zonen ohne Profilangaben
- **GIVEN** Nutzer A hat weder Maximalpuls noch Geburtsdatum angegeben
- **WHEN** die verbundene App `list_cardio_templates` aufruft
- **THEN** ist `zonesAvailable = false`, und die Phase „Belastung“ von „4×4 (Norwegisch)“ hat `target = Zone` mit `zone = 4` ohne bpm
- **AND** nach dem Speichern eines Geburtsdatums ist `zonesAvailable = true`

### Requirement: Intervall-Vorlagen ändern über MCP

Mit Schreibrecht SHALL `save_cardio_template` ohne `templateId` ohne Rückfrage anlegen und mit `templateId` Name und/oder Phasen ändern; `delete_cardio_template` löscht. Ändern und Löschen MUST die Bestätigung nach „Bestätigung vor Ändern und Löschen“ verlangen. Validierung und Grenze MUST vor jeder Rückfrage gelten; gleicher Inhalt endet als `Unchanged`. Mitgelieferte, unbekannte und fremde IDs MUST abgelehnt werden. Unter Protokoll 19 des Schreibgeräts MUST jedes Schreiben ablehnen.

#### Scenario: Werkzeugliste Intervall-Vorlagen
- **GIVEN** eine verbundene App mit Schreibrecht
- **WHEN** sie `tools/list` abruft
- **THEN** enthält die Liste `list_cardio_templates`, `save_cardio_template` und `delete_cardio_template`

#### Scenario: Ohne Schreibrecht
- **GIVEN** die verbundene App hat kein Schreibrecht
- **WHEN** sie die Tools auflistet
- **THEN** fehlen `save_cardio_template` und `delete_cardio_template`, und `list_cardio_templates` ist vorhanden

#### Scenario: 4×4 anlegen
- **GIVEN** Nutzer A hat keine eigene Vorlage
- **WHEN** die verbundene App `save_cardio_template` mit Name „4×4 Rad“ und Phasen Aufwärmen 600 s Zone 2, Belastung 240 s Zone 4 und Erholung 180 s 110–130 bpm aufruft
- **THEN** legt der Server die Vorlage ohne Rückfrage an, und das Telefon zeigt sie nach dem nächsten Sync in „Eigene“

#### Scenario: Ändern mit Bestätigung
- **GIVEN** Nutzer A hat „4×4 Rad“ in Version 1 und der Client unterstützt kein MRTR
- **WHEN** die verbundene App den Namen in „4×4 Ergometer“ ändern will und danach mit dem gelieferten Token aufruft
- **THEN** liefert der erste Aufruf eine Zusammenfassung mit `confirmationToken` und ändert nichts, und erst der zweite speichert Version 2 mit den bisherigen Phasen

#### Scenario: Ungültig oder an der Grenze
- **GIVEN** Nutzer A hat 50 eigene Vorlagen
- **WHEN** die verbundene App eine weitere anlegen oder eine Phase mit 20 s Dauer speichern will
- **THEN** meldet das Tool den Fehler ohne Rückfrage und schreibt nichts

#### Scenario: Gleicher Inhalt
- **GIVEN** Nutzer A hat „4×4 Rad“
- **WHEN** die verbundene App sie mit demselben Namen und denselben Phasen speichert
- **THEN** endet das Tool als `Unchanged` ohne Rückfrage und ohne neue Version

#### Scenario: Stand geändert
- **GIVEN** die verbundene App hat ein Token für die Umbenennung von „4×4 Rad“ erhalten, und danach hat das Telefon ihre Phasen geändert
- **WHEN** sie mit dem Token erneut aufruft
- **THEN** ändert das Tool nichts und meldet, dass sich der Stand geändert hat

#### Scenario: Mitgelieferte und fremde Vorlage
- **GIVEN** Nutzer B hat die Vorlage mit ID X
- **WHEN** die verbundene App von Nutzer A `save_cardio_template` oder `delete_cardio_template` mit `builtin-4x4` oder mit X aufruft
- **THEN** lehnt das Tool `builtin-4x4` mit dem Hinweis ab, die Vorlage unter neuem Namen zu kopieren, meldet für X, dass die Vorlage nicht gefunden wurde, und schreibt nichts

#### Scenario: Löschen mit Bestätigung
- **GIVEN** Nutzer A hat „4×4 Rad“ und eine damit aufgezeichnete Einheit
- **WHEN** die verbundene App `delete_cardio_template` aufruft und danach mit dem Token
- **THEN** löscht erst der zweite Aufruf die Vorlage, die Einheit bleibt unverändert, und das Telefon zeigt die Vorlage nach dem nächsten Sync nicht mehr

#### Scenario: App mit Protokoll 18
- **GIVEN** das Schreibgerät von Nutzer A ist mit Protokoll 18 registriert
- **WHEN** die verbundene App `save_cardio_template` aufruft
- **THEN** meldet das Tool, dass die App aktualisiert werden muss, und der Änderungsfeed bleibt unverändert

### Requirement: Puls beim Teilen über den Connector

`create_share_link` SHALL den Schalter `includeHeartRate` mit denselben Regeln wie die REST-API annehmen; ohne Angabe gilt er bei Training und Tag als an, bei Cardio als aus. `list_share_links` MUST `include.heartRate` liefern. Die Zusammenfassung vor der Bestätigung MUST „Puls“ unter „Enthalten“ nennen, wenn die Seite Puls zeigt, und bei Training, Tag und Cardio unter „Ausgeblendet“, wenn der Schalter aus ist.

#### Scenario: Training mit Puls teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat ein beendetes Training mit Pulsreihe, Nutzer B ist ebenfalls verbunden
- **WHEN** der Assistent von A `create_share_link` für das Training ohne `includeHeartRate` und ohne Token aufruft, danach mit dem Token, und der Assistent von B `list_share_links` aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Enthalten“, A sieht in `list_share_links` den Link mit `include.heartRate = true`, und B sieht keinen Link

#### Scenario: Puls ausgeschaltet
- **GIVEN** Nutzer A hat ein beendetes Training mit Pulsreihe
- **WHEN** der Assistent `create_share_link` mit `includeHeartRate = false` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Ausgeblendet“, und der bestätigte Link speichert `include.heartRate = false`

#### Scenario: Cardio ohne Angabe
- **GIVEN** Nutzer A hat einen Lauf mit Strecke und Pulsreihe
- **WHEN** der Assistent `create_share_link` mit `kind = cardio` ohne `includeHeartRate` aufruft und danach mit dem Token bestätigt
- **THEN** nennt die Zusammenfassung „Puls“ unter „Ausgeblendet“, und der Link speichert `include.heartRate = false`

#### Scenario: Cardio mit Puls
- **GIVEN** derselbe Lauf
- **WHEN** der Assistent `create_share_link` mit `kind = cardio` und `includeHeartRate = true` aufruft
- **THEN** nennt die Zusammenfassung „Puls“ unter „Enthalten“

### Requirement: Teilen-Links für Cardio über den Connector

`create_share_link` SHALL die Art `cardio` mit `cardioSessionId` (aus `list_cardio_sessions`) mit denselben Regeln und Fehlern wie die REST-API und der Bestätigung vor dem Veröffentlichen annehmen. Die Zusammenfassung MUST die Art „Cardio“ und bei einer Einheit mit Strecke „Start und Ziel sind auf 200 m verdeckt“ nennen. `list_share_links` MUST `cardioSessionId` liefern. Eine Einheit eines anderen Kontos MUST als nicht gefunden gelten.

#### Scenario: Lauf teilen mit Bestätigung
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat einen Lauf mit Strecke, Nutzer B ist ebenfalls verbunden
- **WHEN** der Assistent von A `create_share_link` mit `kind = cardio` und der Id des Laufs zuerst ohne und dann mit dem Token aufruft, und der Assistent von B `list_share_links` aufruft
- **THEN** nennt der erste Aufruf die Art „Cardio“, „Start und Ziel sind auf 200 m verdeckt“ und ein Token ohne Link, erst der zweite erstellt den Link, A sieht ihn mit `cardioSessionId`, und B sieht keinen Link

#### Scenario: Einheit eines anderen Kontos
- **GIVEN** Nutzer B kennt die Id eines Laufs von Nutzer A
- **WHEN** der Assistent von B `create_share_link` mit `kind = cardio` und dieser Id aufruft
- **THEN** entsteht kein Link und das Ergebnis meldet, dass die Einheit nicht gefunden wurde

### Requirement: Geschätzte Energie beim Teilen über den Connector

Die Zusammenfassung von `create_share_link` vor der Bestätigung MUST „geschätzte Energie“ unter „Ausgeblendet“ nennen, wenn die Seite deshalb eine Energie weglässt, an derselben Stelle wie der Fuß der Seite. Die Beschreibung des Tools MUST sagen, dass geschätzte Energie nur mit `includeBodyWeight` erscheint und eine Cardio-Einheit nur gemessene oder eingetragene Energie zeigt.

#### Scenario: Training mit geschätzter Energie teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat ein beendetes Training mit geschätzter Energie (Methode `met`)
- **WHEN** der Assistent `create_share_link` ohne `includeBodyWeight` und ohne Token aufruft, danach mit dem Token
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie“, und die Momentaufnahme des bestätigten Links enthält keine Energie

#### Scenario: Mit Körpergewicht
- **GIVEN** dasselbe Training
- **WHEN** der Assistent `create_share_link` mit `includeBodyWeight = true` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „geschätzte Energie“ nicht

#### Scenario: Regel in der Tool-Beschreibung
- **GIVEN** ein mit dem Connector verbundener Assistent
- **WHEN** er die Tools auflistet
- **THEN** sagt die Beschreibung von `create_share_link`, dass eine Schätzung nur mit `includeBodyWeight` erscheint und eine Cardio-Einheit nur gemessene oder eingetragene Energie zeigt

### Requirement: Makroziele beim Teilen über den Connector

Die Zusammenfassung von `create_share_link` vor der Bestätigung MUST „Makroziele“ unter „Ausgeblendet“ nennen, wenn die Seite deshalb Makroziele weglässt, an derselben Stelle wie der Fuß der Seite. Die Beschreibung des Tools MUST sagen, dass Makroziele nur mit `includeBodyWeight` erscheinen, unabhängig von der Herkunft des Ziels.

#### Scenario: Tag mit berechnetem Ziel teilen
- **GIVEN** Nutzer A ist mit Schreibrecht verbunden und hat einen Tag mit Einträgen und einem berechneten Ziel von 2.000 kcal mit 180 g Eiweiß
- **WHEN** der Assistent `create_share_link` mit `kind = day` ohne `includeBodyWeight` und ohne Token aufruft, danach mit dem Token
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Momentaufnahme des bestätigten Links enthält das kcal-Ziel, aber kein Eiweißziel

#### Scenario: Tag mit Körpergewicht
- **GIVEN** derselbe Tag
- **WHEN** der Assistent `create_share_link` mit `includeBodyWeight = true` ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Makroziele“ nicht

#### Scenario: Tag mit von Hand gesetztem Ziel teilen
- **GIVEN** Nutzer B ist mit Schreibrecht verbunden und hat einen Tag mit Einträgen und einem von Hand gesetzten Ziel
- **WHEN** der Assistent `create_share_link` mit `kind = day` ohne `includeBodyWeight` und ohne Token aufruft
- **THEN** nennt die Zusammenfassung „Ausgeblendet: Notizen, Körpergewicht, Makroziele“, und die Liste der Links von Nutzer B enthält keinen Link von Nutzer A

#### Scenario: Regel in der Tool-Beschreibung
- **GIVEN** ein mit dem Connector verbundener Assistent
- **WHEN** er die Tools auflistet
- **THEN** sagt die Beschreibung von `create_share_link`, dass Makroziele nur mit `includeBodyWeight` erscheinen

### Requirement: Steigung in den Cardio-Tools

`get_cardio_session` und `list_cardio_sessions` SHALL bei einer Laufband-Einheit `inclinePercent` liefern. Mit Schreibrecht MUST `log_cardio_session` und `update_cardio_session` `inclinePercent` (0–30, nur `Treadmill`) annehmen, `update_cardio_session` auch über `clear`; sonst ist es ein Tool-Fehler. Die Tool-Beschreibungen MUST „Treadmill (Laufband)“ nennen; `save_training_plan` MUST Cardio-Blöcke `Treadmill` annehmen.

#### Scenario: Laufband nachtragen
- **GIVEN** Nutzer A hat gestern um 7:00 keine Cardio-Einheit, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `log_cardio_session` mit `Treadmill`, gestern, 7:00, 30 min, 5 km und `inclinePercent` 2 aufruft
- **THEN** entsteht eine Einheit `Treadmill` mit 2,0 % und geschätzter Energie mit Methode `speed`, und Nutzer B sieht sie nicht

#### Scenario: Steigung beim Laufen
- **GIVEN** die verbundene App hat Schreibrecht
- **WHEN** sie `log_cardio_session` mit `Running` und `inclinePercent` 2 oder mit `Treadmill` und 31 aufruft
- **THEN** lehnt das Tool mit einer Fehlermeldung ab und speichert nichts

### Requirement: Körperziel in der Trainingsanalyse über MCP

`get_training_analysis` und `get_exercise_context` MUST das aktive Körperziel des angemeldeten Nutzers aus derselben Lesetransaktion wie die Trainings verwenden und das berücksichtigte Ziel nennen. Die Beschreibung von `get_training_analysis` SHALL die Körperziel-Regeln samt −10-%-Heuristik, `Holding` und `Hold` nennen.

#### Scenario: Körperziel Cut
- **GIVEN** Nutzer A hat ein aktives Cut-Ziel und eine eigene Übung, die seit mindestens vier Einheiten bei 3 × 8 mit 60 kg stagniert; Nutzer B hat dieselben Trainings, ein beendetes Cut-Ziel und ein aktives Bulk-Ziel
- **WHEN** die verbundenen Apps von A und B `get_training_analysis` und `get_exercise_context` für ihre Übung aufrufen
- **THEN** liefern beide Tools für A `BodyGoal` `Cut`, Status `Holding` und Empfehlung `Hold` mit 60 kg × 8, für B `BodyGoal` `Bulk`, Status `Stagnating` und `ChangeStimulus`; die Analyse trägt Version `training-analysis-v5`

### Requirement: Vergleich in der Trainingszusammenfassung

`get_workout_summary` SHALL je Übung zum besten Satz den Vorwert mit Training und Datum, die Änderung von Gewicht und Wiederholungen und die Richtung liefern, gerechnet wie in der App. Ohne früheres Training MUST der Vorwert fehlen.

#### Scenario: Vergleich nur aus eigenen Daten
- **GIVEN** Nutzer A drückte morgens 100 kg × 5 und abends 105 kg × 5, Nutzer B hat eigene Trainings mit derselben Übung
- **WHEN** die verbundene App von A `get_workout_summary` für beide Trainings und für ein Training von B aufruft
- **THEN** nennt das Abendtraining als Vorwert das Morgentraining mit 100 kg × 5, +5 kg, 0 Wdh. und Richtung `Up`, das Morgentraining hat keinen Vorwert, und das Training von B bleibt „nicht gefunden“

### Requirement: Ziel von Cardio-Blöcken über MCP

`save_training_plan` SHALL je Cardio-Block ein Ziel annehmen (keins, Zone, Bereich oder Vorlage); ausgelassen MUST es beim bekannten Block bleiben. Eine unbekannte oder fremde Vorlage und ein ungültiges Ziel MUST ein Tool-Fehler sein. Die Bestätigungsfrage MUST ein geändertes Ziel nennen.

#### Scenario: Ziel setzen
- **GIVEN** Nutzer A hat den Plan „Push“ mit einem Crosstrainer-Block, Nutzer B eine eigene Vorlage
- **WHEN** die verbundene App von Nutzer A für den Block Zone 2 setzt und der Nutzer bestätigt
- **THEN** liefert `get_training_plan` das Ziel „Zone 2“
- **AND** mit der Vorlage von Nutzer B meldet das Tool einen Fehler und ändert nichts

### Requirement: Blockbezug und Cardio-Pläne über MCP

`get_cardio_session` und `list_cardio_sessions` SHALL den Cardio-Block, aus dem eine Einheit gestartet wurde, und den dadurch erledigten Plan liefern. `get_training_schedule` und `get_training_today` SHALL bei einem erledigten Cardio-Plan die erledigenden Cardio-Einheiten nennen, getrennt von Trainings.

#### Scenario: Erledigter Cardio-Plan
- **GIVEN** Nutzer A hat heute den geplanten Cardio-Plan aus dem Plan erledigt, Nutzer B hat eigene Einheiten
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** ist der Plan erledigt mit der Einheit von Nutzer A, ohne Trainings-ID und ohne Daten von Nutzer B

### Requirement: Erholungswerte über MCP

Der MCP-Server SHALL das Lese-Tool `get_recovery(from?, through?)` für höchstens 31 Tage (Standard: letzte 7) anbieten. Es MUST je Tag Schlaf mit Herkunft, Ruhepuls und HRV (SDNN) mit Schnitt, Differenz, Zahl der Vergleichstage und Status wie in der App liefern, dazu `recovery-baseline-v1`. Die Beschreibung MUST die Regeln, die Trennung von SDNN und RMSSD und die fehlende medizinische Bewertung nennen.

#### Scenario: Erholung des Nutzers
- **GIVEN** Nutzer A hat 14 Tage mit Ruhepuls 56 bpm und heute 62 bpm, Nutzer B hat eigene Werte
- **WHEN** die verbundene App von Nutzer A `get_recovery` aufruft
- **THEN** enthält heute Ruhepuls 62, Schnitt 56, Differenz 6 und Status `AboveAverage`, und kein Wert stammt von B

#### Scenario: Schlaf aus dem Check-in
- **GIVEN** heute 420 Minuten Schlaf im Check-in und 340 Minuten aus Apple Health
- **WHEN** die verbundene App `get_recovery` aufruft
- **THEN** ist der Schlaf 420 Minuten mit Herkunft `CheckIn`

#### Scenario: Zeitraum der Erholungswerte
- **WHEN** die verbundene App mehr als 31 Tage abfragt
- **THEN** meldet das Tool einen Fehler statt Daten

### Requirement: Zeit- und Streckensätze über MCP

Lesetools SHALL Dauer und Strecke der Sätze, die neuen Rekordarten und den Vergleich bei Zeit und Strecke liefern. `log_workout` und `update_workout` MUST Dauer und Strecke schreiben und Werte ablehnen, die nicht zum Übungstyp passen, auch ein Gewicht bei „auf Zeit“; die Meldung nennt die erwarteten Felder. `save_exercise` SHALL die neuen Übungstypen annehmen. Diese Schreibtools verlangen eine App ab `SyncProtocol.TimedSetsVersion`.

#### Scenario: Unterarmstütz nachtragen
- **GIVEN** Nutzer A mit einer aktuellen App
- **WHEN** der Assistent ein Training mit Unterarmstütz und 60 Sekunden einträgt
- **THEN** liefert `get_workout` für A 60 Sekunden ohne Wiederholungen, und Nutzer B sieht das Training nicht

#### Scenario: Wiederholungen für eine Halteübung
- **GIVEN** ein Unterarmstütz auf Zeit
- **WHEN** der Assistent 12 Wiederholungen eintragen will
- **THEN** lehnt das Tool ab und nennt die Dauer in Sekunden als erwartetes Feld

### Requirement: Pausen über MCP

Der MCP-Server SHALL mit `save_training_break` eine Pause anlegen oder ändern und mit `delete_training_break` löschen, nach den Regeln der App. Betrifft der Aufruf eine vorhandene Pause, MUST er die Bestätigung einholen; dieselbe Pause noch einmal ergibt `Unchanged`. Beide Tools MUST ablehnen, solange das Schreibgerät ein Protokoll unter `SyncProtocol.TrainingBreaksVersion` spricht. `reschedule_workout` MUST einen Pausentag als Ziel ablehnen.

#### Scenario: Pause anlegen und ändern
- **GIVEN** Nutzer A hat feste Tage ohne Pause, Nutzer B einen eigenen Rhythmus mit Pause
- **WHEN** die verbundene App von Nutzer A `save_training_break` für nächste Woche aufruft und danach das Ende um zwei Tage verlängert
- **THEN** entsteht die Pause ohne Rückfrage, die Änderung verlangt eine Bestätigung, und die Pause von Nutzer B bleibt unverändert

#### Scenario: Ziel in der Pause
- **GIVEN** Nutzer A hat am Freitag eine Pause
- **WHEN** die verbundene App `reschedule_workout` mit Ziel Freitag aufruft
- **THEN** lehnt das Tool ab und nennt die Pause

### Requirement: Pausen über MCP kürzen und erklären

`save_training_break` MUST eine vorhandene Pause mit gleichem ersten Tag immer kürzen, auch wenn sie vor mehr als 366 Tagen begann oder danach noch länger als 366 Tage ist. `reschedule_workout` MUST Verschieben und Überspringen eines Trainings, das an einem Pausentag entfällt (Status `OnBreak`), ablehnen und die Pause als Grund nennen; `Restore` holt ein dorthin verschobenes Training weiter zurück.

#### Scenario: Alte lange Pause kürzen
- **GIVEN** Nutzer A hat eine zusammengefasste Pause, die vor 400 Tagen begann und in 10 Tagen endet, Nutzer B eine eigene Pause
- **WHEN** die verbundene App von Nutzer A sie mit `replacesFrom` und gleichem ersten Tag auf gestern enden lässt und bestätigt
- **THEN** endet sie gestern, obwohl sie noch 400 Tage lang ist, und die Pause von Nutzer B bleibt unverändert

#### Scenario: Neue oder verlängerte Pause über 366 Tage
- **GIVEN** Nutzer A hat eine Pause von 5 Tagen ab morgen
- **WHEN** die verbundene App eine neue Pause von 367 Tagen einträgt oder diese mit `replacesFrom` auf 367 Tage verlängert
- **THEN** lehnt das Tool beides ab und ändert nichts

#### Scenario: Training in der Pause verschieben oder überspringen
- **GIVEN** morgen ist Pause, und der Rhythmus sieht dort Push vor
- **WHEN** die verbundene App `reschedule_workout` für morgen mit `Move` oder `Skip` aufruft
- **THEN** lehnt das Tool ab, nennt die Pause als Grund und ändert nichts

#### Scenario: Verschobenes Training aus der Pause zurückholen
- **GIVEN** Push von heute liegt verschoben auf morgen, und danach wurde für morgen eine Pause eingetragen
- **WHEN** die verbundene App `reschedule_workout` für morgen mit `Restore` aufruft
- **THEN** steht Push wieder an seinem Tag

### Requirement: Wochenserie und Pausen lesen über MCP

`get_training_schedule` und `get_training_today` SHALL alle Pausen, je Tag die Zugehörigkeit zu einer Pause, entfallene Trainings und bei einem Wochenziel die Wochenserie wie die App liefern. `get_week_review` SHALL die Serie bis zum Ende der Woche und die pausierte Woche nennen. Die Daten MUST nur vom angemeldeten Nutzer stammen.

#### Scenario: Serie lesen
- **GIVEN** Nutzer A hat das Wochenziel 1 und in den drei Vorwochen je ein Training, Nutzer B andere Trainings
- **WHEN** die verbundene App von Nutzer A `get_training_today` aufruft
- **THEN** nennt das Ergebnis die Serie 3 und nichts von Nutzer B

### Requirement: Kein Grund einer Pause

Tool-Beschreibungen, Server-Anweisungen und Skills MUST Assistenten anweisen, nicht nach dem Grund einer Pause zu fragen und keinen zu speichern. Sie MUST NOT die Wochenserie als Druckmittel nutzen oder vor ihrem Ende warnen.

#### Scenario: Nutzer möchte pausieren
- **GIVEN** der Nutzer sagt dem Assistenten „Ich trainiere nächste Woche nicht“
- **WHEN** der Assistent nach den Anweisungen des Servers handelt
- **THEN** trägt er nach der Zusage des Nutzers die Pause ein, ohne nach dem Grund zu fragen

### Requirement: Körpermaße lesen über MCP

`list_body_measurements` SHALL die Messungen des verbundenen Nutzers in einem Zeitraum von höchstens 3660 Tagen (Standard 366) liefern, älteste zuerst, und je Maß im Zeitraum ersten, vorherigen und letzten Wert mit Datum sowie beide Veränderungen, gerechnet wie in der App. Ein nicht gemessenes Maß MUST leer sein; Tage ohne Werte MUST fehlen.

#### Scenario: Maße lesen
- **GIVEN** zwei Nutzer mit Messungen, der verbundene mit Taille 84 und 82,5 cm
- **WHEN** der Assistent `list_body_measurements` aufruft
- **THEN** erhält er nur dessen Tage und für die Taille 82,5 cm mit −1,5 cm zur vorherigen Messung

### Requirement: Körpermaße schreiben über MCP

`save_body_measurements` SHALL Maße eines Tages bis heute setzen und mit `clear` leeren; andere Maße des Tages MUST bleiben. Ändern oder Leeren gespeicherter Werte MUST vorher bestätigt werden, neue Werte in leeren Maßen nicht. Ein Maß zugleich als Wert und in `clear` MUST ein Fehler sein. Das Schreibgerät MUST mindestens `SyncProtocol.BodyMeasurementsVersion` sprechen.

#### Scenario: Neue Werte und Korrektur
- **GIVEN** heute ist die Taille mit 82,5 cm gespeichert
- **WHEN** der Assistent die Hüfte mit 98 cm einträgt und danach die Taille auf 82 cm ändert
- **THEN** wird die Hüfte sofort gespeichert, die Taille erst nach der Bestätigung

#### Scenario: Messung löschen
- **GIVEN** ein Tag mit Taille und Hüfte
- **WHEN** der Assistent beide mit `clear` leert und der Nutzer bestätigt
- **THEN** listet `list_body_measurements` den Tag nicht mehr

#### Scenario: Schreibgerät zu alt
- **GIVEN** das aktive Schreibgerät spricht ein Protokoll unter `SyncProtocol.BodyMeasurementsVersion`
- **WHEN** der Assistent Maße einträgt
- **THEN** lehnt das Tool ab und nennt das nötige App-Update

### Requirement: Kein Zugriff auf Fortschrittsfotos

Kein Tool SHALL Fortschrittsfotos, ihre Tage oder ihre Anzahl lesen oder schreiben; das ist eine Ausnahme der Parität, weil die Fotos das iPhone nie verlassen. Die Anweisungen für Assistenten MUST das sagen und auf die App verweisen.

#### Scenario: Frage nach Fotos
- **GIVEN** eine verbundene KI-App
- **WHEN** der Nutzer sie bittet, seine Fortschrittsfotos zu vergleichen
- **THEN** findet sie kein Tool dafür, und die Anweisungen nennen die Seite „Fortschrittsfotos“ in der App
