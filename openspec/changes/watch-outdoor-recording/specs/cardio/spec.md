## MODIFIED Requirements

### Requirement: Watch-App während Cardio

Startet auf dem iPhone eine Cardio-Einheit mit der Uhr als Quelle, MUST die Gainer-Watch-App automatisch starten und eine Workout-Sitzung mit Live-Puls führen. Ihre Hauptseite SHALL groß die aktive Dauer, ein Zonenband 1–5 mit der Zone als Wort und dem Puls sowie unten Energie und Distanz zeigen; ihre Sitzung misst diese Werte für das iPhone. Auf der Uhr allein MUST sich nur eine Outdoor-Einheit starten lassen. Während der Erholungsmessung MUST die Uhr weiter Puls liefern.

#### Scenario: Start auf dem iPhone
- **GIVEN** die Uhr ist als Quelle gemerkt
- **WHEN** der Nutzer auf dem iPhone eine Einheit „Laufen“ startet
- **THEN** startet die Watch-App, zeigt groß die Dauer, das Zonenband mit der Zone als Wort und den Puls, und das iPhone erhält ihre Pulswerte sowie Energie und Distanz

#### Scenario: Zone ohne Farbe erkennbar
- **GIVEN** eine laufende Einheit mit Zonen 1–5 und Puls 142 in Zone 3
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** ist das dritte Segment höher und umrandet, daneben steht „Zone 3“ und „142“, der Hintergrund bleibt schwarz, und VoiceOver liest „Zone 3, Puls 142“

#### Scenario: Kein Pulssignal
- **GIVEN** eine laufende Einheit, und die Uhr misst keinen Puls
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** bleibt das Zonenband ohne Markierung, und daneben steht „Kein Signal“

#### Scenario: Energie und Distanz auf der Uhr
- **GIVEN** eine laufende Einheit „Laufen“ mit gezählten 212 kcal und 3 420 m der Uhr
- **WHEN** die Uhr die Hauptseite zeigt
- **THEN** stehen unten „3,42 km“ und „212 kcal“; ohne Uhrwerte steht dort nur der Puls, nie eine Schätzung

## REMOVED Requirements

### Requirement: Aufbau der Watch-App

**Reason**: Das Szenario „Leerlauf unverändert“ gilt nicht mehr; im Leerlauf bietet die Uhr den Start draußen an.
**Migration**: Ersetzt durch „Aufbau der Watch-App mit Start draußen“ mit gleichem Seitenaufbau und neuem Leerlauf.

## ADDED Requirements

### Requirement: Aufbau der Watch-App mit Start draußen

Bei laufender Einheit SHALL die Watch-App rechts die Hauptseite zeigen, mit der sie öffnet, links die Steuerseite mit seltenen Aktionen; ohne solche Aktionen nur die Hauptseite. Bei neuer Session-ID, neuem Zustandstyp und nach jeder Aktion der Steuerseite MUST sie auf die Hauptseite wechseln. Die Hauptseite zeigt Titel, groß die Hauptinfo, höchstens eine Hauptaktion und unten die Fußzeile; in großer Schrift darf sie scrollen. Im Leerlauf MUST sie „Draußen starten“ zeigen.

#### Scenario: Öffnen auf der Hauptseite
- **GIVEN** die Uhr zeigt die Steuerseite einer Cardio-Einheit
- **WHEN** der Nutzer die Einheit am iPhone beendet und die Erholung beginnt
- **THEN** zeigt die Uhr die Hauptseite der Erholung

#### Scenario: Große Schrift
- **GIVEN** die größte Bedienungshilfen-Schriftgröße auf der Uhr
- **WHEN** die Uhr „Satz bereit“ zeigt
- **THEN** lässt sich die Hauptseite scrollen, und Hauptwert und „Satz erledigt“ sind vollständig erreichbar, ohne abgeschnitten zu sein

#### Scenario: Leerlauf mit Start
- **GIVEN** auf dem iPhone läuft keine Einheit, und die Uhr zeichnet nichts auf
- **WHEN** die Uhr-App geöffnet wird
- **THEN** zeigt sie „Gainer“, „Draußen starten“ mit „Laufen“, „Gehen“, „Wandern“ und „Rad draußen“ und darunter „Geräte, Training und Ruhemessung startest du am iPhone.“, ohne Steuerseite

### Requirement: Outdoor-Aufzeichnung auf der Uhr

Tippt der Nutzer im Leerlauf eine Sportart an, MUST die Uhr sofort eine Workout-Sitzung draußen starten und Strecke, Puls und Energie selbst aufzeichnen, auch ohne erreichbares iPhone. Orte MUST sie mit den Grenzen der „GPS-Aufzeichnung“ am iPhone filtern. In der Pause MUST sie keine Punkte und keine Energie zählen. Den Standort MUST sie nur zwischen Start und Ende lesen („Beim Verwenden“). Ist er abgelehnt, eingeschränkt oder ungenau, MUST sie „Standort aus“ mit „Ohne Strecke starten“ zeigen.

#### Scenario: Lauf ohne iPhone
- **GIVEN** das iPhone ist nicht erreichbar, und der Standort ist freigegeben
- **WHEN** der Nutzer auf der Uhr „Laufen“ antippt
- **THEN** beginnt sofort eine Aufzeichnung mit laufender Dauer und Strecke

#### Scenario: Ungenauer Ort auf der Uhr
- **GIVEN** eine laufende Aufzeichnung auf der Uhr
- **WHEN** watchOS einen Ort mit 40 m Genauigkeit meldet
- **THEN** speichert die Uhr keinen Punkt

#### Scenario: Pause auf der Uhr
- **GIVEN** eine laufende Aufzeichnung auf der Uhr
- **WHEN** der Nutzer auf der Steuerseite „Pause“ tippt, 200 m geht und „Fortsetzen“ tippt
- **THEN** kommen in der Pause keine Punkte hinzu, und die 200 m zählen nicht zur Distanz

#### Scenario: Standort abgelehnt
- **GIVEN** der Nutzer hat den Standort für Gainer auf der Uhr abgelehnt
- **WHEN** er „Rad draußen“ antippt
- **THEN** zeigt die Uhr „Standort aus“ und „Ohne Strecke starten“, und dieser Knopf startet eine Aufzeichnung ohne Strecke

#### Scenario: iPhone-Einheit läuft
- **GIVEN** auf dem iPhone läuft eine Cardio-Einheit mit der Uhr als Quelle
- **WHEN** der Nutzer die Uhr-App öffnet
- **THEN** zeigt sie diese Einheit und keinen Start

### Requirement: Anzeige der Uhraufzeichnung

Während einer Aufzeichnung auf der Uhr SHALL die Hauptseite oben Sportart und GPS-Zustand (Schwellen wie „GPS-Zustand live“), groß die aktive Dauer, Distanz aus der Strecke, aktuelles Tempo und Ø (Rad km/h), unten Puls und kcal zeigen, ohne Karte und ohne Zonen. Ohne Ort oder Strecke MUST sie „–“ statt Distanz und Tempo zeigen. In der Pause MUST die Dauer stehen und „Fortsetzen“ die Hauptaktion sein. „iPhone nicht erreichbar“ MUST NOT erscheinen.

#### Scenario: Werte beim Laufen auf der Uhr
- **GIVEN** eine Aufzeichnung auf der Uhr mit 4,21 km, aktuell 5:12 pro km, Ø 5:20 pro km und 6 m Genauigkeit
- **WHEN** die Hauptseite aktualisiert
- **THEN** zeigt sie „4,21“ km, „5:12“, „Ø 5:20 /km“ und „GPS gut“, und VoiceOver liest „Tempo 5 Minuten 12 pro Kilometer“

#### Scenario: Rad auf der Uhr
- **GIVEN** eine Aufzeichnung „Rad draußen“ mit 28,4 km/h aktuell
- **WHEN** die Hauptseite aktualisiert
- **THEN** zeigt sie „28,4“ unter „km/h“ statt eines Tempos pro Kilometer

#### Scenario: GPS sucht auf der Uhr
- **GIVEN** eine Aufzeichnung auf der Uhr ohne bisherigen Ort
- **WHEN** die Hauptseite erscheint
- **THEN** läuft die Dauer, oben steht „GPS sucht …“, und Distanz und Tempo zeigen „–“

### Requirement: Ende auf der Uhr

„Beenden“ MUST eine Aufzeichnung auf der Uhr ab 60 s aktiver Dauer ohne Nachfrage auf der Uhr speichern; darunter MUST die Uhr „Speichern“ und „Verwerfen“ anbieten, und „Verwerfen“ löscht sie sofort. Nach dem Speichern SHALL die Uhr „Gespeichert auf der Uhr“ mit Distanz und Dauer zeigen und nach der Bestätigung des iPhones „Ans iPhone übergeben“. Start, Speichern und Verwerfen SHALL spürbar sein; Speichern wird angesagt.

#### Scenario: Beenden nach 24 Minuten ohne iPhone
- **GIVEN** eine Aufzeichnung auf der Uhr von 24 min, das iPhone ist nicht erreichbar
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** zeigt die Uhr „Gespeichert auf der Uhr“ und „Geht ans iPhone, sobald es erreichbar ist.“

#### Scenario: Kurze Aufzeichnung verwerfen
- **GIVEN** eine Aufzeichnung auf der Uhr von 30 s
- **WHEN** der Nutzer „Beenden“ und dann „Verwerfen“ tippt
- **THEN** ist die Aufzeichnung gelöscht, und der Leerlauf zeigt keine wartende Einheit

#### Scenario: Bestätigung kommt an
- **GIVEN** die Uhr zeigt „Gespeichert auf der Uhr“
- **WHEN** das iPhone die Einheit bestätigt
- **THEN** wechselt die Ansicht zu „Ans iPhone übergeben“

### Requirement: Übergabe der Uhraufzeichnung

Die Uhr MUST eine Aufzeichnung mindestens alle 10 s sichern und eine beendete übertragen, bis das iPhone sie mit ihrer ID bestätigt; erst dann löscht sie sie, ohne Zeitlimit. Scheitert eine Übertragung oder startet die App neu, MUST sie erneut senden. Endet die Sitzung ohne „Beenden“ (Akku, Absturz), MUST die Uhr die Aufzeichnung bis zur letzten Sicherung beenden und übergeben. Unbestätigte Einheiten SHALL der Leerlauf mit „1 Einheit wartet aufs iPhone“ zeigen.

#### Scenario: iPhone später erreichbar
- **GIVEN** eine beendete Aufzeichnung auf der Uhr, das iPhone war nicht erreichbar
- **WHEN** das iPhone wieder erreichbar ist und Gainer öffnet
- **THEN** erhält es die Einheit, bestätigt sie, und die Uhr löscht sie

#### Scenario: Akku leer
- **GIVEN** eine Aufzeichnung auf der Uhr, zuletzt nach 31:40 gesichert, dann ist der Akku leer
- **WHEN** die Uhr-App wieder startet
- **THEN** ist die Aufzeichnung mit 31:40 beendet und wartet aufs iPhone

#### Scenario: Zwei wartende Einheiten
- **GIVEN** zwei beendete, unbestätigte Aufzeichnungen
- **WHEN** die Uhr den Leerlauf zeigt
- **THEN** steht dort „2 Einheiten warten aufs iPhone“

### Requirement: Grenzen der Uhraufzeichnung

Endet eine Aufzeichnung auf der Uhr in einer Pause, MUST der Pausenbeginn als Ende gelten, wie am iPhone. Als Ende MUST die Uhr höchstens 24 h nach dem Start speichern. Ab 200 Pausen MUST sie „Pause“ nicht mehr anbieten. Eine kurze Aufzeichnung ohne Antwort auf „Speichern“ oder „Verwerfen“ MUST sie nach einem Neustart der App verwerfen, statt sie zu übergeben.

#### Scenario: Beenden in der Pause
- **GIVEN** eine Aufzeichnung auf der Uhr, pausiert seit 30:00
- **WHEN** der Nutzer bei 34:00 „Beenden“ tippt
- **THEN** endet die Einheit bei 30:00 ohne Pause am Ende

#### Scenario: 200 Pausen
- **GIVEN** eine Aufzeichnung auf der Uhr mit 200 abgeschlossenen Pausen
- **WHEN** der Nutzer die Steuerseite öffnet
- **THEN** fehlt „Pause“, und die Aufzeichnung läuft mit Puls und Energie weiter

#### Scenario: Kurze Einheit und Neustart
- **GIVEN** eine Aufzeichnung von 30 s, die Uhr fragt „Speichern“ oder „Verwerfen“
- **WHEN** die App vor einer Antwort endet und neu startet
- **THEN** ist die Aufzeichnung verworfen, und das iPhone erhält sie nicht

### Requirement: Uhraufzeichnung im iPhone

Das iPhone MUST eine übertragene Aufzeichnung auch im Hintergrund annehmen und beim Start, bei Rückkehr und nach Empfang mit angemeldetem Konto als Cardio-Einheit mit ihrer ID anlegen: wie eine iPhone-Aufzeichnung berechnet (Distanz, Splits, Höhe, Bestzeiten aus der Strecke; Puls je 5 s), ohne Quelle, Energie mit Herkunft „Apple Watch“. Danach MUST es sie bestätigen. Eine bekannte oder gelöschte ID MUST es nur bestätigen, eine unlesbare weder anlegen noch bestätigen.

#### Scenario: Lauf von der Uhr
- **GIVEN** eine übertragene Laufaufzeichnung über 5,3 km mit Strecke
- **WHEN** der Nutzer Gainer auf dem iPhone öffnet
- **THEN** zeigt das Tagebuch einen Lauf mit 5,3 km, Karte und Splits, und Apple Health erhält ihn mit Route vom iPhone

#### Scenario: Doppelte Zustellung
- **GIVEN** eine bereits angelegte Einheit von der Uhr
- **WHEN** dieselbe Datei erneut ankommt
- **THEN** entsteht keine zweite Einheit, und das iPhone bestätigt sie erneut

#### Scenario: Gelöschte Einheit von der Uhr
- **GIVEN** der Nutzer hat eine von der Uhr übernommene Einheit gelöscht
- **WHEN** dieselbe Datei erneut ankommt
- **THEN** kommt die Einheit nicht zurück

#### Scenario: Abgemeldet
- **GIVEN** in der iPhone-App ist niemand angemeldet
- **WHEN** eine Aufzeichnung ankommt
- **THEN** bleibt sie im Eingang, bis sich ein Konto anmeldet

### Requirement: Uhraufzeichnung und iPhone-Einheit

Startet das iPhone eine Einheit mit der Uhr als Quelle, während die Uhr selbst aufzeichnet, MUST die Aufzeichnung der Uhr unverändert weiterlaufen; das Ende einer iPhone-Einheit MUST sie nicht beenden. Die Uhr MUST auch bei eigener Aufzeichnung ihr Workout verwerfen, damit Apple Health die Einheit nur vom iPhone erhält.

#### Scenario: iPhone startet während der Aufzeichnung
- **GIVEN** die Uhr zeichnet einen Lauf auf
- **WHEN** der Nutzer auf dem iPhone eine Einheit mit der Uhr als Quelle startet und beendet
- **THEN** läuft die Aufzeichnung der Uhr weiter, und die iPhone-Einheit erhält keine Pulswerte der Uhr

#### Scenario: Kein Workout der Uhr in Apple Health
- **GIVEN** „Trainings automatisch sichern“ ist an, und eine auf der Uhr aufgezeichnete Einheit wurde vom iPhone übernommen
- **WHEN** der Nutzer Apple Health öffnet
- **THEN** gibt es dort genau ein Workout, das der Gainer-App auf dem iPhone
