## MODIFIED Requirements

### Requirement: Apple Watch im Krafttraining

Ist die Uhr als Pulsquelle gemerkt, MUST die Gainer-Watch-App beim Start eines Krafttrainings automatisch starten. Ihre Hauptseite SHALL je Zustand die Hauptinfo groß zeigen: Satz bereit (Übung, Satzpunkte, „Satz n/m“ bzw. „Aufwärmen“, „zuletzt …“ und Wertfelder, sonst das Ziel), Pause (Restzeit, nächster Satz oder nächste Übung), „Alle Sätze erledigt“ oder „Noch keine Übung“. „Training beenden“ MUST auf der Steuerseite stehen. Ihre Sitzung misst zusätzlich aktive Energie für das iPhone.

#### Scenario: Training mit Uhr
- **GIVEN** die Uhr ist als Pulsquelle gemerkt
- **WHEN** der Nutzer auf dem iPhone ein Training startet und Bankdrücken mit drei Sätzen und Vorwert 80 kg × 8 einträgt
- **THEN** zeigt die Hauptseite der Uhr „Bankdrücken“, drei Satzpunkte mit dem ersten umrandet, „Satz 1/3“, „zuletzt 80 × 8“, die Felder „Kg“ mit 80 und „Wdh.“ mit 8 und „Satz erledigt“, nach „Pause starten“ groß den Countdown mit „Nächster Satz 80 kg × 8“, und das iPhone erhält ihre Energie

#### Scenario: Satzpunkte nach Abhaken am iPhone
- **GIVEN** ein aktives Training mit Bankdrücken, vier Sätzen, davon zwei erfasst
- **WHEN** der Nutzer am iPhone Satz 3 abhakt
- **THEN** zeigt die Uhr drei gefüllte Punkte, den vierten umrandet und „Satz 4/4“, und VoiceOver liest „Satz 4 von 4, 3 erledigt“

#### Scenario: Aufwärmsatz
- **GIVEN** der nächste offene Satz ist ein Aufwärmsatz
- **WHEN** die Uhr ihn zeigt
- **THEN** steht unter den Satzpunkten „Aufwärmen“ statt „Satz n/m“

#### Scenario: Nächste Übung in der Pause
- **GIVEN** der zuletzt erledigte Satz gehört zu Bankdrücken, der nächste offene Satz zu Kniebeuge mit Vorwert 100 kg × 5, und der Pausentimer läuft
- **WHEN** die Uhr die Pause zeigt
- **THEN** steht unter der Restzeit „Nächste Übung“ mit „Kniebeuge“ und „100 kg × 5“ statt „Nächster Satz“, ohne Wertfelder

#### Scenario: Alle Sätze erledigt
- **GIVEN** ein aktives Training, alle Sätze erfasst, kein Pausentimer läuft
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht groß „Alle Sätze erledigt“ mit der Dauer, und die Hauptaktion ist „Training beenden“

#### Scenario: Noch keine Übung
- **GIVEN** ein aktives Training ohne einen einzigen Satz
- **WHEN** die Uhr den Zustand zeigt
- **THEN** steht „Noch keine Übung“ mit dem Hinweis „Übung am iPhone hinzufügen“ und ohne Hauptaktion

### Requirement: Satz von der Uhr abhaken

„Satz erledigt“ auf der Uhr MUST den nächsten offenen Satz auf dem iPhone mit den auf der Uhr gezeigten Werten abhaken wie ein Tipp auf seinen Satzstatus und dabei wie auf dem iPhone die Satzzeit setzen. Die Uhr MUST den Knopf nur anbieten, wenn die Werte den Satz vollständig machen. Befehle für ein anderes Training, für einen Satz, der weder der nächste offene noch schon erfasst ist, oder mit ungültigen Werten MUST das iPhone verwerfen. RIR und Notiz des Satzes bleiben unverändert.

#### Scenario: Satz von der Uhr abhaken
- **GIVEN** ein aktives Training, nächster offener Satz „Bankdrücken Satz 2 von 4“ mit Vorwert 80 kg × 8
- **WHEN** der Nutzer auf der Uhr ohne Drehen „Satz erledigt“ tippt
- **THEN** steht auf dem iPhone 80 kg × 8 in Satz 2, der Satz gilt als erfasst, und die Uhr zeigt Satz 3

#### Scenario: Eine Wiederholung weniger
- **GIVEN** der nächste offene Satz hat Vorwert 80 kg × 8
- **WHEN** der Nutzer „Wdh.“ auf der Uhr auf 7 dreht und „Satz erledigt“ tippt
- **THEN** zeigt das iPhone in diesem Satz 80 × 7, und der Satz gilt als erfasst

#### Scenario: Kein Vorwert
- **GIVEN** der nächste offene Satz gehört zu einer Übung, die nie eingetragen wurde
- **WHEN** die Uhr den Satz zeigt und der Nutzer 40 kg und 10 Wdh. einstellt und „Satz erledigt“ tippt
- **THEN** standen zuvor beide Felder auf „–“ mit „Mit Krone einstellen“ und gedämpftem „Satz erledigt“, und das iPhone zeigt genau 40 × 10

#### Scenario: Startwerte aus dem letzten Satz
- **GIVEN** der nächste offene Satz hat keinen Vorwert, ein vorheriger Satz derselben Übung im Training ist mit 60 kg × 8 erfasst
- **WHEN** die Uhr den Satz zeigt und der Nutzer ohne Drehen „Satz erledigt“ tippt
- **THEN** standen die Felder auf 60 und 8, und das iPhone trägt 60 × 8 ein

#### Scenario: Satzzeit von der Uhr
- **GIVEN** ein aktives Training, nächster offener Satz mit Vorwert, die Puls-Aufzeichnung ist aus
- **WHEN** der Nutzer um 18:05:30 auf der Uhr „Satz erledigt“ tippt
- **THEN** trägt der Satz 18:05:30 als Satzzeit

#### Scenario: Ungültige Werte
- **GIVEN** ein aktives Training mit offenem Satz
- **WHEN** ein Befehl „Satz erledigt“ mit 0 Wdh., mehr als 10000 Wdh., einem Gewicht über 10000 kg oder einem nicht endlichen Gewicht ankommt
- **THEN** verwirft das iPhone den Befehl und ändert nichts

#### Scenario: RIR und Notiz bleiben
- **GIVEN** der nächste offene Satz hat am iPhone RIR 2 und eine Notiz
- **WHEN** der Nutzer ihn auf der Uhr mit 80 × 7 abhakt
- **THEN** trägt der Satz 80 × 7 mit unverändertem RIR und unveränderter Notiz

#### Scenario: Fremdes Training oder anderer Satz
- **GIVEN** ein aktives Training mit offenem Satz 2 und unerfasstem Satz 3
- **WHEN** ein Befehl „Satz erledigt“ mit fremder Session-ID oder für Satz 3 ankommt
- **THEN** verwirft das iPhone den Befehl und ändert nichts

## ADDED Requirements

### Requirement: Werte mit der Krone einstellen

In „Satz bereit“ MUST die Digital Crown das Wertfeld mit Fokus in Rasten einstellen: Gewicht in 0,5 kg (Pfund-Konto 1 lb) von 0 bis 10000 kg, Wiederholungen in 1 von 1 bis 10000. Der Fokus SHALL auf „Wdh.“ liegen, fehlt ein Pflichtwert auf dem ersten fehlenden; Antippen wechselt ihn. „Satz erledigt“ MUST gedämpft sein, bis die Pflichtwerte der Übungsart stehen, das iPhone erreichbar ist und kein Befehl aussteht. Die Uhr hält Werte nur im Arbeitsspeicher.

#### Scenario: Grenze
- **GIVEN** „Wdh.“ steht auf 1
- **WHEN** der Nutzer die Krone weiter nach unten dreht
- **THEN** bleibt der Wert 1, statt „zuletzt …“ steht 2 s lang „Mindestens 1 Wdh.“, und VoiceOver sagt den Hinweis an; entsprechend „Mindestens 0 kg“, „Höchstens 10000 kg“ und „Höchstens 10000 Wdh.“, im Pfund-Konto „Mindestens 0 lbs“ und „Höchstens 22046 lbs“

#### Scenario: Start zwischen zwei Stufen
- **GIVEN** das Gewicht startet bei 81,25 kg
- **WHEN** der Nutzer die Krone um eine Raste nach oben bzw. nach unten dreht
- **THEN** zeigt „Kg“ 81,5 bzw. 81

#### Scenario: Pfund-Konto
- **GIVEN** das Konto zeigt Gewichte in Pfund
- **WHEN** der Nutzer „Lbs“ auf der Uhr auf 176 stellt und „Satz erledigt“ tippt
- **THEN** zeigt das iPhone in diesem Satz 176 lbs

#### Scenario: Übung ohne Gewicht
- **GIVEN** der nächste offene Satz gehört zu Klimmzügen (nur Körpergewicht) mit Vorwert 10 Wdh.
- **WHEN** die Uhr den Satz zeigt
- **THEN** steht „zuletzt 10 Wdh.“ über einem breiten Feld „Wdh.“ mit 10, das immer die Krone hat

#### Scenario: Zusatzgewicht und Unterstützung
- **GIVEN** der nächste offene Satz gehört zu Dips mit Zusatzgewicht und Vorwert 10 × 8
- **WHEN** die Uhr den Satz zeigt
- **THEN** stehen „zuletzt 10 × 8“, „+Kg“ mit 10 und „Wdh.“ mit 8, und „Satz erledigt“ bleibt auch mit leerem „+Kg“ verfügbar; eine unterstützte Übung zeigt „Unterst. Kg“, dort ist das Gewicht Pflicht

#### Scenario: Große Schrift
- **GIVEN** die Uhr nutzt eine Bedienungshilfen-Schriftgröße
- **WHEN** sie „Satz bereit“ zeigt
- **THEN** stehen die Felder untereinander in voller Breite, die Krone scrollt die Seite, bis der Nutzer ein Feld antippt, erneutes Antippen gibt sie dem Scrollen zurück, und weder Werte noch „Satz erledigt“ sind abgeschnitten

#### Scenario: Abgedunkelt
- **GIVEN** der Nutzer hat „Wdh.“ auf 7 gedreht
- **WHEN** die Uhr sich abdunkelt und wieder aufhellt
- **THEN** waren die Werte gedimmt, ohne Umrandung, Knopf und Seitenpunkte, die Krone änderte nichts, und danach steht weiter 7

#### Scenario: iPhone nicht erreichbar
- **GIVEN** das iPhone ist nicht erreichbar
- **WHEN** der Nutzer auf der Uhr Werte dreht
- **THEN** ändern sich die Werte, „iPhone nicht erreichbar“ steht in der Kopfzeile, und „Satz erledigt“ bleibt gedämpft, bis das iPhone wieder erreichbar ist

#### Scenario: VoiceOver
- **GIVEN** VoiceOver ist an und der nächste offene Satz zeigt 82,5 kg × 7
- **WHEN** der Nutzer die Felder ansteuert und nach oben wischt
- **THEN** liest VoiceOver „Gewicht, 82,5 Kilogramm“ bzw. „Wiederholungen, 7“, eine Wischgeste ändert den Wert um eine Stufe, ein leeres Feld heißt „kein Wert“, und ein gedämpftes „Satz erledigt“ gilt als nicht verfügbar

#### Scenario: Neustart der Watch-App
- **GIVEN** der Nutzer hat auf der Uhr Werte gedreht, aber nicht abgehakt
- **WHEN** die Watch-App neu startet
- **THEN** zeigt sie die Startwerte des iPhones

### Requirement: Letzte Änderung gilt zwischen Uhr und iPhone

Je Satz MUST die jüngere Änderung von Gewicht und Wiederholungen gelten, ohne Dialog: Liegt eine Änderung am iPhone nach der letzten Drehung auf der Uhr, übernimmt die Uhr die Werte des iPhones und das iPhone behält sie; liegt die Drehung danach, gelten die Werte der Uhr. Bei gleicher Zeit gilt das iPhone. Einen schon erfassten Satz MUST ein Befehl der Uhr nur mit einer neueren Drehung ändern; er bleibt erfasst und behält seine Satzzeit.

#### Scenario: Gleichzeitig am iPhone geändert
- **GIVEN** der Nutzer hat auf der Uhr „Wdh.“ auf 7 gedreht
- **WHEN** er danach am iPhone im selben Satz 9 Wdh. einträgt und auf der Uhr „Satz erledigt“ tippt
- **THEN** zeigt die Uhr 9, und das iPhone trägt 9 Wdh. ein

#### Scenario: Drehung nach der iPhone-Änderung
- **GIVEN** der Nutzer hat am iPhone im nächsten offenen Satz 9 Wdh. eingetragen
- **WHEN** er danach auf der Uhr „Wdh.“ auf 7 dreht und „Satz erledigt“ tippt
- **THEN** trägt das iPhone 7 Wdh. ein

#### Scenario: Erfasster Satz mit neuerer Drehung
- **GIVEN** der Nutzer hat einen Satz am iPhone mit 80 × 8 erfasst, die Uhr zeigt ihn noch
- **WHEN** er danach auf der Uhr „Wdh.“ auf 7 dreht und „Satz erledigt“ tippt
- **THEN** trägt der Satz 80 × 7, bleibt erfasst und behält seine Satzzeit

#### Scenario: Erfasster Satz ohne neuere Drehung
- **GIVEN** der Nutzer hat einen Satz am iPhone erfasst, die Uhr zeigt ihn noch ohne oder mit älterer Drehung
- **WHEN** er auf der Uhr „Satz erledigt“ tippt
- **THEN** ändert sich am iPhone nichts

#### Scenario: Laufende Eingabe am iPhone
- **GIVEN** der Nutzer tippt im nächsten offenen Satz am iPhone noch, die Werte sind schon vollständig gespeichert
- **WHEN** er auf der Uhr „Satz erledigt“ tippt
- **THEN** endet die Eingabe am iPhone wie beim Verlassen des Feldes, und für die Werte gilt die jüngere Änderung

### Requirement: Kronen-Eingabe zwischen App-Versionen

Die Uhr MUST Werte nur senden, wenn das iPhone die Werte-Eingabe anbietet; sonst zeigt sie „Satz bereit“ wie ohne Krone. Das iPhone MUST „Satz erledigt“ ohne Werte wie bisher mit den Vorwerten ausführen. Der Vertrag zwischen Uhr und iPhone bleibt bei Schema 1, ohne neuen Befehlswert.

#### Scenario: Ältere Uhr
- **GIVEN** eine Watch-App ohne Kronen-Eingabe und ein iPhone mit ihr
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** füllt das iPhone die leeren Felder mit den Vorwerten wie bisher, ohne Datenverlust

#### Scenario: Älteres iPhone
- **GIVEN** eine Watch-App mit Kronen-Eingabe und ein iPhone ohne sie
- **WHEN** die Uhr „Satz bereit“ zeigt
- **THEN** zeigt sie „Ziel 80 kg × 8“ bzw. „Werte am iPhone eintragen“ ohne Wertfelder und sendet keine Werte
