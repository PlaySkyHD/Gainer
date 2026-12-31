# year-review Specification

## Purpose

Der Jahresrückblick zeigt das letzte abgeschlossene Trainingsjahr als Folge von Karten aus den lokalen Daten, fragt vorher nach auffälligen Sätzen und lässt sich als Bild teilen.

## Requirements

### Requirement: Zeitraum und Mindestdaten

Der Rückblick SHALL das letzte abgeschlossene Kalenderjahr nach lokaler Zeit zeigen; eine Einheit zählt zum Jahr ihres lokalen Starttags. Trainingstag ist ein Tag mit beendetem, nicht gelöschtem Krafttraining oder nicht gelöschter Cardio-Einheit. Unter 5 Trainingstagen MUST der Einstieg fehlen; nach dem Öffnen steht dann „Für deinen Rückblick fehlen noch Trainings.“. Er MUST ohne Verbindung aus lokalen Daten entstehen.

#### Scenario: Einheit an Silvester
- **GIVEN** ein Training, das am 31. Dezember 2026 um 23:30 Uhr lokaler Zeit begann
- **WHEN** der Rückblick für 2026 entsteht
- **THEN** zählt es zu 2026

#### Scenario: Zu wenige Trainingstage
- **GIVEN** 4 Trainingstage im Vorjahr
- **WHEN** der Nutzer im Januar Übersicht und Statistik öffnet
- **THEN** fehlen Karte und Zeile; mit 5 Trainingstagen erscheinen beide

### Requirement: Auffällige Sätze

Vor dem Rückblick SHALL die App erfasste Sätze gegen den Median aller anderen Sätze derselben Übung und Art bis Jahresende prüfen, ab 8 Vergleichswerten und ohne Aufwärmsätze. Auffällig sind Wiederholungen ab dem 3-Fachen mit mindestens 10 Abstand sowie Gewichte ab dem 3-Fachen oder bis zu einem Drittel mit mindestens 5 kg Abstand. Sehr leichte Dropsätze, Zeit- und Tragesätze MUST NOT gemeldet werden.

#### Scenario: Wiederholungen
- **GIVEN** üblich sind 10 Wiederholungen
- **WHEN** Sätze mit 101, 15 und 1 Wiederholungen geprüft werden
- **THEN** ist nur der mit 101 auffällig

#### Scenario: Gewicht
- **GIVEN** üblich sind 40 kg
- **WHEN** Sätze mit 4, 60 und 400 kg geprüft werden
- **THEN** sind 4 kg und 400 kg auffällig, ein Dropsatz mit 4 kg nicht

#### Scenario: Zu wenige Vergleichswerte
- **GIVEN** nur 7 andere Sätze der Übung
- **WHEN** ein Satz mit dem 10-Fachen geprüft wird
- **THEN** meldet die App nichts

### Requirement: Prüfseite

Ist ein auffälliger Satz offen, SHALL beim Öffnen zuerst „Stimmen diese Sätze?“ mit Übung, Datum, Satz, Wert und üblichem Wert erscheinen. „Korrigieren“ MUST das Training öffnen und danach neu lesen. „Weiter zum Rückblick“ MUST immer nutzbar sein. Offene Sätze MUST NOT in Werte oder Bedingungen des Rückblicks einfließen; Tag und Dauer des Trainings zählen. Die App DARF NICHT selbst Sätze ändern.

#### Scenario: Korrigiert
- **GIVEN** ein gemeldeter Satz mit 80 statt 8 Wiederholungen
- **WHEN** der Nutzer ihn über „Korrigieren“ auf 8 ändert und zurückkehrt
- **THEN** ist er von der Seite verschwunden

#### Scenario: Offen gelassen
- **GIVEN** ein offener Satz
- **WHEN** der Nutzer „Weiter zum Rückblick“ tippt
- **THEN** fehlt der Satz in allen Karten, Training und Statistik bleiben unverändert, und beim nächsten Öffnen fragt die App erneut

### Requirement: Bestätigung auf dem Gerät

„Stimmt so“ SHALL den Satz für Satz-ID, Gewicht und Wiederholungen bestätigen und „Rückgängig“ anbieten. Bestätigungen MUST je Konto auf dem Gerät liegen und einen Neustart überstehen; sie DÜRFEN NICHT synchronisiert werden. Ändert sich ein Wert, MUST die App erneut prüfen. Lässt sich die Bestätigung nicht speichern, MUST der Satz offen bleiben und ein Fehler erscheinen.

#### Scenario: Neustart und zweites Konto
- **GIVEN** ein mit „Stimmt so“ bestätigter Satz
- **WHEN** die App neu startet
- **THEN** fragt sie nicht erneut, und ein anderes Konto auf dem Gerät ist unberührt

#### Scenario: Wert geändert
- **GIVEN** ein bestätigter Satz mit 101 Wiederholungen
- **WHEN** er auf 111 geändert wird
- **THEN** meldet die App ihn wieder

### Requirement: Gleichzeitige Änderungen an Bestätigungen

Scheitert das Speichern einer Bestätigung oder eines „Rückgängig“, SHALL der offene Rückblick für alle anderen Sätze den gespeicherten Stand zeigen, auch wenn sich dieser währenddessen geändert hat.

#### Scenario: Andere Bestätigung während eines Fehlers
- **GIVEN** Satz A wird noch gespeichert, und der Nutzer tippt im neu geöffneten Rückblick bei Satz B „Stimmt so“
- **WHEN** A gespeichert wird und B scheitert
- **THEN** zählt A im offenen Rückblick mit, und B bleibt offen

### Requirement: Rückmeldung zur Bestätigung

Scheitert das Speichern, SHALL der Fehler am betroffenen Satz stehen, nach dem Verlassen der Prüfseite als kurze Meldung. Eine Änderung nach dem Schließen, etwa „Rückgängig“, MUST die Übersichtskarte und einen neu geöffneten Rückblick aktualisieren.

#### Scenario: Fehler in langer Liste
- **GIVEN** zehn offene Sätze und ein Gerät, das nicht speichern kann
- **WHEN** der Nutzer beim ersten Satz „Stimmt so“ tippt
- **THEN** steht der Fehler an diesem Satz und wird angesagt

#### Scenario: Rückgängig nach dem Schließen
- **GIVEN** ein bestätigter Satz und ein geschlossener und neu geöffneter Rückblick
- **WHEN** der Nutzer in der ersten Meldung „Rückgängig“ tippt
- **THEN** zählt der Satz weder im offenen Rückblick noch auf der Übersichtskarte mit

### Requirement: Karten mit Bedingung

Der Rückblick SHALL bis zu zehn Karten in fester Reihenfolge zeigen: Trainingstage, Schätzfrage zum Volumen, Zeit, Reihenfolge, Muskeln, mehr Gewicht, eine Übung, besondere Tage, Körpergewicht, Abschluss. Die erste und letzte MUST immer erscheinen, jede andere nur mit genügend Daten. Sätze MUST wie in der Statistik zählen, einschließlich der Einstellung für Aufwärmsätze. Muskeln, Gewichts- und Übungsvergleich zählen nie Aufwärmsätze.

#### Scenario: Volumen an der Grenze
- **GIVEN** 5 Krafttrainings mit zusammen 6 t
- **WHEN** der Rückblick entsteht
- **THEN** erscheint die Schätzfrage; mit 5.999 kg oder 4 Krafttrainings fehlt sie

#### Scenario: Nur Cardio
- **GIVEN** ein Jahr mit 5 Cardio-Einheiten von je 40 Minuten
- **WHEN** der Rückblick entsteht
- **THEN** besteht er aus der ersten und der letzten Karte

### Requirement: Karten zu Volumen und Zeit

Die Schätzfrage SHALL einen Regler in Tonnen und nach „Auflösen“ das Volumen, einen Vergleich mit einem Objekt und die Abweichung zeigen, ab 6 t und 5 Krafttrainings. Die Abweichung MUST aus den angezeigten Werten entstehen. Die Zeitkarte erscheint ab 5 Stunden; Krafttraining zählt ohne die aktive Zeit überlappender Cardio-Einheiten, Cardio ohne Pausen.

#### Scenario: Regler
- **GIVEN** ein Volumen von 310 t
- **WHEN** die Schätzfrage erscheint
- **THEN** reicht der Regler von 10 bis 800 t in Schritten von 5 t und beginnt bei 400 t

#### Scenario: Zu niedrig geschätzt
- **GIVEN** 310 t und eine Schätzung von 250 t
- **WHEN** der Nutzer „Auflösen“ tippt
- **THEN** steht dort „Du hast 250 t getippt, also 60 t zu wenig.“

### Requirement: Unvollständiges Volumen

Fehlt ohne Check-in Körpergewicht in der Summe, SHALL die aufgelöste Schätzkarte darauf hinweisen. Abschlusskarte und geteiltes Bild MUST die Tonnen dann weglassen.

#### Scenario: Körpergewicht fehlt
- **GIVEN** ein Volumen über 6 t und Liegestütze vor dem ersten Check-in
- **WHEN** der Nutzer „Auflösen“ tippt
- **THEN** steht dort zusätzlich „Ohne Check-in fehlt dein Körpergewicht in der Summe.“, und auf dem geteilten Bild fehlen die Tonnen

### Requirement: Karten zu Reihenfolge und Muskeln

Die Karte zur Reihenfolge SHALL nur im Modus Reihenfolge mit mindestens 2 Plänen erscheinen, wenn mindestens 10 Folgepaare und davon mindestens 80 % dem Plan nach dem vorigen Slot entsprechen. Die Muskelkarte MUST mindestens 10 gewichtete Sätze des stärksten Muskels verlangen und bei Gleichstand mit dem zweiten fehlen.

#### Scenario: Grenze der Reihenfolge
- **GIVEN** 10 Folgepaare, davon 8 in der Reihenfolge
- **WHEN** der Rückblick entsteht
- **THEN** steht dort „8 von 10 Mal kam genau das, was dran war.“; mit 7 richtigen fehlt die Karte

#### Scenario: Zwei Muskeln gleichauf
- **GIVEN** Brust und Latissimus mit je 40 gewichteten Sätzen
- **WHEN** der Rückblick entsteht
- **THEN** fehlt die Muskelkarte

### Requirement: Karten zu Fortschritt und Tagen

„Mehr Gewicht“ SHALL ab 2 Übungen erscheinen, deren schwerster Satz vom ersten zum letzten von mindestens 3 Trainings über mindestens 14 Tage stieg. „Eine Übung“ zeigt eine andere Übung mit gleichem Gewicht und mindestens 2 Wiederholungen mehr. „Besondere Tage“ zeigt Weihnachten, sonst bis zu 3 feste Feiertage und Silvester. Die Gewichtskarte braucht 6 Check-ins über 28 Tage und 0,5 kg Unterschied, MUST ohne Wertung sein und nie geteilt werden.

#### Scenario: Weihnachten
- **GIVEN** Trainings am 25. Dezember und am 1. Mai
- **WHEN** der Rückblick entsteht
- **THEN** steht dort „Der 25. Dezember? Du warst da.“ ohne den 1. Mai

#### Scenario: Gewicht fast gleich
- **GIVEN** 6 Check-ins über 28 Tage und ein Unterschied von gerundet 0,4 kg
- **WHEN** der Rückblick entsteht
- **THEN** fehlt die Gewichtskarte

### Requirement: Bedienung der Kartenfolge

Die Karten SHALL als Vollbild mit Fortschrittsbalken und × erscheinen. Tippen auf die rechten 68 % MUST weiter, auf die linken 32 % zurück führen; Tasten und Regler haben Vorrang. Die App DARF NICHT selbst weiterschalten. Auf der ersten Karte bewirkt Zurück nichts, auf der letzten Weiter nichts; „Noch mal ansehen“ führt zur ersten. Schätzung und Auflösung bleiben bis zum Schließen erhalten.

#### Scenario: Schätzkarte überspringen
- **GIVEN** die Schätzfrage ist nicht aufgelöst
- **WHEN** der Nutzer rechts tippt und wieder zurück
- **THEN** steht der Regler auf seinem letzten Wert, und „Auflösen“ ist noch möglich

#### Scenario: Laden schlägt fehl
- **GIVEN** die lokalen Daten lassen sich nicht lesen
- **WHEN** der Nutzer den Rückblick öffnet
- **THEN** stehen dort „Dein Rückblick konnte nicht geladen werden.“, „Erneut versuchen“ und ×

### Requirement: Bewegung und Barrierefreiheit

Der Wechsel SHALL eine Wischblende von 520 ms sein; Tippen währenddessen MUST ihn sofort beenden und den nächsten starten. Der zweite Tipp eines Doppeltipps auf eine Taste DARF NICHT blättern. Mit „Bewegung reduzieren“ MUST alles sofort vollständig stehen. VoiceOver MUST jede Karte als einen vollständigen Satz lesen, „Zurück“, „Weiter“ und „Schließen“ als eigene Tasten bieten und den Wechsel ansagen. Ab Textgröße 1,3 scrollt der Inhalt; nichts DARF abgeschnitten sein oder überlappen.

#### Scenario: Schnelles Tippen
- **GIVEN** ein laufender Wechsel zur zweiten Karte
- **WHEN** der Nutzer erneut rechts tippt
- **THEN** endet er sofort, und der Wechsel zur dritten beginnt

#### Scenario: Doppeltipp auf eine Taste
- **GIVEN** die Schätzkarte vor dem Auflösen
- **WHEN** der Nutzer doppelt auf „Auflösen“ tippt
- **THEN** löst sie sich auf und bleibt stehen

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist aktiv
- **WHEN** der Nutzer „Weiter“ auslöst
- **THEN** sagt die App „Karte 2 von 10“ an, und die Karte ist ein Element mit Überschrift, Werten und Zusatz

### Requirement: Sounds und Haptik der Karten

Jeder Kartenwechsel SHALL kurz ploppen und leicht ticken. „Auflösen“ SHALL ticken, solange die Zahl hochzählt, und mit Aufprall und kräftigem Schlag enden. Vorwärts erreicht, SHALL „Übung des Jahres“ 350 ms später einen Akkord mit mittlerem Schlag und der Abschluss ein Finale mit Erfolgsmuster geben. Ein Wechsel oder Schließen MUST Laufendes und Geplantes beenden. Mit „Bewegung reduzieren“ MUST Plopp und Ticken entfallen; Akkord, Finale und Aufprall kommen sofort.

#### Scenario: Auflösen
- **GIVEN** die Schätzkarte mit Ton
- **WHEN** der Nutzer „Auflösen“ tippt
- **THEN** tickt es 0,9 s, dann folgt der Aufprall mit kräftigem Schlag

#### Scenario: Schnell weiter
- **GIVEN** der Wechsel zu „Übung des Jahres“ läuft seit 200 ms
- **WHEN** der Nutzer weiter tippt
- **THEN** ploppt der neue Wechsel, und Akkord samt Schlag bleiben aus

#### Scenario: Zurück
- **GIVEN** die Karte nach „Übung des Jahres“
- **WHEN** der Nutzer zurück tippt
- **THEN** ploppt und tickt es, ohne Akkord

#### Scenario: Bewegung reduziert
- **GIVEN** „Bewegung reduzieren“ ist an
- **WHEN** der Nutzer „Auflösen“ tippt
- **THEN** kommt sofort nur der Aufprall mit kräftigem Schlag

### Requirement: Ton-Knopf

Neben × SHALL ein Ton-Knopf mit mindestens 44 pt stehen, für VoiceOver „Ton“ als Umschalter. Der Ton ist zuerst an. Ausschalten MUST einen laufenden Ton sofort beenden und DARF die Haptik NICHT ändern. Die Wahl SHALL je Konto auf diesem Gerät für alle Jahre gelten und das Gerät NICHT verlassen. Lässt sie sich nicht lesen, ist der Ton an; lässt sie sich nicht speichern, gilt sie bis zum Schließen.

#### Scenario: Ton aus
- **GIVEN** der Nutzer hat den Ton ausgeschaltet und den Rückblick geschlossen
- **WHEN** er ihn erneut öffnet und weiter tippt
- **THEN** bleibt es still, der Tick ist spürbar, und der Knopf zeigt den durchgestrichenen Lautsprecher

### Requirement: Wiedergabe neben anderem Ton

Die Sounds des Rückblicks SHALL dem Stummschalter folgen und andere Wiedergabe weder anhalten noch leiser stellen. Läuft ein Timerton oder eine Cardio-Ansage, MUST der Rückblick stumm bleiben und deren Wiedergabe unverändert lassen. Scheitert die Wiedergabe, bleiben Bedienung und Anzeige unverändert.

#### Scenario: iPhone stumm, Musik läuft
- **GIVEN** das iPhone ist stumm, und Musik läuft
- **WHEN** der Nutzer weiter tippt
- **THEN** ist nur der Tick spürbar, und die Musik läuft gleich laut weiter

#### Scenario: Timerton läuft
- **GIVEN** der Timerton der Satzpause spielt
- **WHEN** der Nutzer im Rückblick weiter tippt
- **THEN** spielt der Timerton zu Ende, und der Plopp bleibt aus

### Requirement: Bild teilen

„Bild teilen“ SHALL ein PNG mit 1080 × 1920 Pixeln erzeugen und das Teilen-Menü öffnen; ein Doppeltipp teilt einmal. Es MUST nur „Gainer“, das Jahr, das Strahlenbild und bis zu vier Zahlen enthalten, nie Körpergewicht, Ernährung, Übungsnamen oder Kontodaten. Die Datei MUST im temporären Ordner liegen und nach dem Menü gelöscht werden, auch bei Fehlern. Ein Fehler zeigt „Das Bild konnte nicht erstellt werden.“, der Rückblick bleibt offen.

#### Scenario: Geteilt
- **GIVEN** die letzte Karte
- **WHEN** der Nutzer „Bild teilen“ zweimal schnell tippt und das Menü schließt
- **THEN** öffnete sich das Menü einmal, und die temporäre Datei ist gelöscht

#### Scenario: Fehler
- **GIVEN** das Teilen schlägt fehl
- **WHEN** der Nutzer „Bild teilen“ tippt
- **THEN** erscheint der Fehlertext, die Datei ist gelöscht, und ein neuer Versuch ist möglich

### Requirement: Nur in der App

Der Rückblick SHALL nur in der App entstehen. Es DARF kein MCP-Tool, keine Serverberechnung und keinen öffentlichen Link dafür geben, und Bestätigungen auffälliger Sätze DÜRFEN das Gerät NICHT verlassen. Die zugrunde liegenden Trainings, Cardio-Einheiten und Check-ins bleiben über die vorhandenen Lese-Tools abrufbar.

#### Scenario: Assistent fragt nach dem Jahr
- **GIVEN** ein verbundener Assistent
- **WHEN** er nach dem Jahresrückblick fragt
- **THEN** gibt es dafür kein Tool, und die Trainings des Jahres liefert weiter `list_workouts`
