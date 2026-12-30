## ADDED Requirements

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
