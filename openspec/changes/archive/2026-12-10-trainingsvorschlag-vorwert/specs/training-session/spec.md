## ADDED Requirements

### Requirement: Vorschlag als Vorwert

Ist „Vorschläge als Vorwerte“ an, SHALL das laufende Training beim Öffnen und nach jeder Blockänderung je Übung die Empfehlung der Trainingsanalyse rechnen (3 Monate, `today` = lokaler Starttag, nur abgeschlossene Trainings, lokal und offline). Offene Arbeitssätze, deren Vorwert-Gewicht dem Topgewicht der Vorwertquelle entspricht oder die keinen Vorwert haben, MUST vorgeschlagenes Gewicht und Wiederholungen als Platzhalter zeigen; fehlt ein Teil, bleibt dort der Vorwert.

#### Scenario: Vorschlag in den Arbeitssätzen
- **GIVEN** ein Training aus einem Plan mit Bankdrücken, die letzte Einheit war 3 × 12 bei 90 kg, und beide Schalter sind an
- **WHEN** das Training geöffnet wird
- **THEN** zeigen die Arbeitssätze die Platzhalter 92,5 und 6, unter Satz 1 steht „zuletzt 90 × 12“, und Abhaken von Satz 1 speichert 92,5 kg × 6

#### Scenario: Ausnahmen bei den Sätzen
- **GIVEN** Bankdrücken mit zwei Aufwärmsätzen, drei Arbeitssätzen mit Vorwert 90 kg und einem Back-off-Satz mit Vorwert 70 kg, Satz 2 ist mit 85 kg × 10 eingetragen, die Empfehlung ist 92,5 kg × 6
- **WHEN** das Training angezeigt wird
- **THEN** zeigen Satz 1 und 3 die Platzhalter 92,5 und 6, Aufwärmsätze und Back-off-Satz behalten ihre Vorwerte, und Satz 2 bleibt 85 kg × 10

#### Scenario: Reizwechsel und fehlende Empfehlung
- **GIVEN** für Kniebeuge lautet die Empfehlung „Reiz wechseln“, und für Rudern gibt es zu wenige Daten für eine Empfehlung
- **WHEN** das Training angezeigt wird
- **THEN** zeigen beide Übungen die Werte vom letzten Mal als Platzhalter, und nur Kniebeuge zeigt eine Hinweiszeile

#### Scenario: Schalter aus
- **GIVEN** „Vorschläge als Vorwerte“ ist aus
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Platzhalter die Werte vom letzten Mal, es gibt keine Hinweiszeile, und die Trainingsanalyse zeigt die Empfehlung weiterhin

#### Scenario: Gewichtseinheit lb
- **GIVEN** die Gewichtseinheit ist lb, und die Empfehlung ist 92,5 kg × 6
- **WHEN** das Training angezeigt wird
- **THEN** zeigen Platzhalter und Hinweiszeile das Gewicht in lb

### Requirement: Hinweiszeile zum Vorschlag

Ist zusätzlich „Vorschlag-Hinweis anzeigen“ an, SHALL über Aufwärmhinweis und Spaltenköpfen eine nicht tippbare Zeile im Stil des Aufwärmhinweises stehen: „Vorschlag: 92,5 kg × 6“ fett, dahinter „ · “ und die Begründung ohne den Wert. Bei „Reiz wechseln“ steht nur die Begründung. Die Zeile wächst wie die Satzzeilen höchstens 1,5-fach, MUST bei großer Schrift umbrechen statt abzuschneiden, und VoiceOver MUST sie als ein Element lesen.

#### Scenario: Hinweis bei Gewichtssteigerung
- **GIVEN** die Empfehlung für Bankdrücken ist 92,5 kg × 6 nach 3 × 12 bei 90 kg
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 92,5 kg × 6 · Oberes Ende von 6–12 Wdh. in allen Sätzen erreicht.“

#### Scenario: Hinweis bei Schlafbremse
- **GIVEN** die Schlafbremse hält Bankdrücken nach einer Nacht mit 340 Minuten bei 90 kg × 12
- **WHEN** das Training angezeigt wird
- **THEN** steht über den Sätzen „Vorschlag: 90 kg × 12 · Gewicht halten: letzte Nacht 5 h 40 min Schlaf (6 h oder weniger).“

#### Scenario: Nur der Hinweis aus
- **GIVEN** „Vorschläge als Vorwerte“ ist an und „Vorschlag-Hinweis anzeigen“ ist aus
- **WHEN** das Training angezeigt wird
- **THEN** zeigen die Platzhalter den Vorschlag, und es gibt keine Hinweiszeile

#### Scenario: Größte Schrift
- **GIVEN** die größte Barrierefreiheits-Schriftgröße
- **WHEN** die Hinweiszeile erscheint
- **THEN** bricht sie um, ohne abgeschnitten zu werden oder Satzzeilen zu überdecken, und VoiceOver liest sie als ein Element

### Requirement: Schalter für Vorschläge im Trainingsmenü

Das Trainingsmenü SHALL nach „Aufwärmhinweis“ und vor „Details in Live-Aktivität“ den Schalter „Vorschläge als Vorwerte“ mit dem Untertitel „Aus: Werte vom letzten Mal; Vorschläge nur in der Trainingsanalyse“ zeigen und nur bei eingeschaltetem Zustand darunter „Vorschlag-Hinweis anzeigen“. Ein Umschalten MUST sofort auf offene Platzhalter und Hinweiszeile wirken.

#### Scenario: Hinweis-Schalter ausgeblendet
- **GIVEN** das Trainingsmenü ist offen und beide Schalter sind an
- **WHEN** der Nutzer „Vorschläge als Vorwerte“ ausschaltet
- **THEN** verschwindet „Vorschlag-Hinweis anzeigen“, und Platzhalter und Hinweiszeile zeigen sofort den Stand ohne Vorschlag

#### Scenario: VoiceOver
- **GIVEN** das Trainingsmenü ist offen
- **WHEN** VoiceOver die neuen Schalter erreicht
- **THEN** liest es sie als Schalter mit Titel und Wert

## MODIFIED Requirements

### Requirement: Vorwerte als Platzhalter

Leere Gewichts- und Wiederholungsfelder SHALL den positionsgleichen Satz desselben Satztyps der Vorwertquelle, bei „Vorschlag als Vorwert“ den Vorschlag, als Platzhalter zeigen, in jedem offenen Satz in Geist Mono Regular und Platzhalterfarbe; unter dem aktuellen Satz steht „zuletzt 95 × 8“ vom letzten Mal. Platzhalter MUST NOT gespeichert werden, bis der Nutzer sie einträgt, den Haken tippt oder sie beim Beenden übernimmt; „Ohne Werte beenden“ verwirft sie.

#### Scenario: Platzhalter anzeigen
- **GIVEN** das letzte Training mit Bankdrücken enthielt 100 kg × 8 und 100 kg × 7
- **WHEN** ein neues Training mit zwei leeren Bankdrück-Sätzen geöffnet wird
- **THEN** zeigt Satz 1 die Vorschläge 100 × 8 und Satz 2 die Vorschläge 100 × 7, beide normal in Platzhalterfarbe, unter Satz 1 steht „zuletzt 100 × 8“, und die gespeicherten Werte beider Sätze bleiben leer

#### Scenario: Platzhalter per Tipp übernehmen
- **GIVEN** der aktuelle Satz zeigt die Vorschläge 100 × 8
- **WHEN** der Nutzer auf das Statusfeld rechts in der Zeile tippt
- **THEN** werden 100 kg und 8 Wiederholungen als eigene Werte gespeichert, und der nächste offene Satz wird zum aktuellen Satz, dessen Vorschläge weiterhin normal in Platzhalterfarbe stehen

#### Scenario: Keine Vorwerte vorhanden
- **GIVEN** es gibt kein früheres Training mit dieser Übung
- **WHEN** ein Satz angezeigt wird
- **THEN** bleiben die Felder leer, es steht kein „zuletzt …“ und kein „Vorschlag“ darunter und das Statusfeld ist nicht tippbar

#### Scenario: Beenden verwirft den Entwurf
- **GIVEN** der einzige offene Satz zeigt die Vorschläge 95 × 8 und nichts ist eingetragen
- **WHEN** der Nutzer „Beenden“ und im Fehlwerte-Dialog „Ohne Werte beenden“ tippt
- **THEN** zählt der Dialog den Satz mit „1 Satz ist noch offen.“, und nach dem Beenden bleiben Gewicht und Wiederholungen des Satzes leer

#### Scenario: Fußzeile bei aktivem Vorschlag
- **GIVEN** die letzte Einheit war 90 kg × 12, und der aktuelle Satz zeigt den Vorschlag 92,5 × 6
- **WHEN** der Satz angezeigt wird
- **THEN** steht darunter weiterhin „zuletzt 90 × 12“

### Requirement: Satzlabel übernimmt Vorwerte

Das Statusfeld rechts in der Satzzeile SHALL eine Trefferfläche von 52 × 52 pt haben und nur dann tippbar sein, wenn der angezeigte Platzhalter (Vorwert oder Vorschlag) mindestens ein leeres Feld des Satzes füllen würde; sonst ist er für VoiceOver nur Anzeige. Die Übernahme SHALL genau die angezeigten Platzhalter speichern und mit leichter Haptik und der Ansage „Vorwert für Satz n übernommen“ bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver das Statusfeld erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

#### Scenario: Vorschlag übernehmen
- **GIVEN** Satz 1 zeigt den Vorschlag 92,5 × 6, die letzte Einheit war 90 kg × 12
- **WHEN** der Nutzer auf das Statusfeld tippt
- **THEN** speichert Satz 1 92,5 kg und 6 Wiederholungen

### Requirement: Training beenden mit Fehlwerte-Dialog

Beim Beenden MUST das System prüfen, ob Sätze fehlende Pflichtwerte haben. Gibt es solche Sätze, SHALL ein Dialog „Training beenden?“ mit dem kurzen Text „n Sätze sind noch offen.“ (bzw. „1 Satz ist noch offen.“) erscheinen, ohne Liste je Übung. Er bietet „Mit Vorwerten beenden“ (tonal, kein Signal; Werte vom letzten Mal, nie Vorschläge), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ zum Abbrechen an. Ohne fehlende Werte wird direkt beendet.

#### Scenario: Vorwerte übernehmen
- **GIVEN** ein Satz ohne Wiederholungen und mit vorhandenem Vorwert 100 kg × 8
- **WHEN** der Nutzer beendet und „Mit Vorwerten beenden“ wählt
- **THEN** werden nur die leeren Felder mit 100 kg beziehungsweise 8 gefüllt, bereits eingetragene Werte bleiben unverändert und die Endzeit wird gesetzt

#### Scenario: Vorwert fehlt bei Übernahme
- **GIVEN** ein leerer Satz ohne passenden Vorwert
- **WHEN** der Nutzer „Mit Vorwerten beenden“ wählt
- **THEN** bleiben dessen Felder leer und es wird weder 0 noch ein geschätzter Wert eingesetzt

#### Scenario: Trotzdem beenden
- **GIVEN** Sätze mit fehlenden Werten
- **WHEN** der Nutzer „Ohne Werte beenden“ wählt
- **THEN** wird die Endzeit gesetzt und die fehlenden Werte bleiben leer

#### Scenario: Weitertrainieren
- **GIVEN** der Fehlwerte-Dialog ist offen
- **WHEN** der Nutzer „Weitertrainieren“ wählt
- **THEN** bleibt das Training ohne Endzeit aktiv und unverändert

#### Scenario: Offene Sätze je Übung
- **GIVEN** Kniebeuge mit offenem Satz 3 und Rudern mit drei leeren Sätzen
- **WHEN** der Nutzer „Beenden“ tippt
- **THEN** zeigt der Dialog „Training beenden?“ und „4 Sätze sind noch offen.“ ohne Liste je Übung und die Aktionen „Mit Vorwerten beenden“ (tonal), „Ohne Werte beenden“ (destruktiv) und „Weitertrainieren“ (Abbrechen)

#### Scenario: Fehlwerte-Dialog bei großer Schrift
- **GIVEN** Textgröße 2 und fünf Übungen mit langen Namen und je drei offenen Sätzen
- **WHEN** der Fehlwerte-Dialog erscheint
- **THEN** sind Frage, Text und alle drei Aktionen ohne Scrollen vollständig lesbar, und keine Knopfbeschriftung bricht mitten im Wort um

#### Scenario: Beenden bei aktivem Vorschlag
- **GIVEN** Bankdrücken zeigt den Vorschlag 92,5 × 6 in drei leeren Sätzen, die letzte Einheit war 3 × 12 bei 90 kg
- **WHEN** der Nutzer beendet und „Mit Vorwerten beenden“ wählt
- **THEN** speichern die drei Sätze je 90 kg × 12, nicht 92,5 kg × 6

### Requirement: Erster Satz früh im Bild bei großer Schrift

Ab Textgröße 1,3 SHALL das laufende Training den ersten Satz nach oben rücken: Der Aufwärmhinweis steht einzeilig, wächst höchstens 1,5-fach und wird gekürzt, zuerst um die wiederholte Einheit („Aufwärmen 47,5 · 75 kg“), dann um das Wort („47,5 · 75 kg“), erst danach mit Auslassungszeichen; VoiceOver hört den ganzen Hinweis. Titel und Übungsname wachsen höchstens 1,5-fach, die Abstände über den Übungen werden knapper. Die Hinweiszeile zum Vorschlag bricht um und darf ihn verschieben.

#### Scenario: Aufwärmhinweis bei großer Schrift
- **GIVEN** Kniebeuge mit Vorwert 95 kg und den Standardstufen, Textgröße 2,0 auf 320 pt
- **WHEN** das Training angezeigt wird
- **THEN** steht neben der Flamme einzeilig „47,5 · 75 kg“, und VoiceOver liest „Aufwärmhinweis: Aufwärmen 47,5 kg · 75 kg“

#### Scenario: Aktueller Satz im ersten Bild
- **GIVEN** ein laufendes Training mit Kniebeuge und drei offenen Sätzen ohne Hinweiszeile zum Vorschlag auf 320 × 568 pt bei Textgröße 2,0
- **WHEN** das Training erscheint
- **THEN** stehen die Felder des aktuellen Satzes und „Notiz zum Satz“ ohne Scrollen im Bild, und nichts läuft über

#### Scenario: Normale Schrift unverändert
- **GIVEN** dieselbe Übung bei Textgröße 1
- **WHEN** das Training angezeigt wird
- **THEN** steht der Hinweis vollständig als „Aufwärmen 47,5 kg · 75 kg“

#### Scenario: Hinweiszeile bei großer Schrift
- **GIVEN** Kniebeuge mit einem Vorschlag und der Hinweiszeile auf 320 × 568 pt bei Textgröße 2,0
- **WHEN** das Training angezeigt wird
- **THEN** steht die Hinweiszeile mehrzeilig und vollständig über dem Aufwärmhinweis, und nichts läuft über

### Requirement: Satz von der Uhr abhaken

„Satz erledigt“ auf der Uhr MUST den nächsten offenen Satz auf dem iPhone abhaken wie ein Tipp auf seinen Satzstatus und dabei wie auf dem iPhone die Satzzeit setzen. Dabei kommen die Werte vom letzten Mal in die leeren Felder, die die Uhr zeigt, nie ein Vorschlag. Die Uhr MUST den Knopf nur anbieten, wenn das den Satz vollständig macht. Befehle für ein anderes Training oder einen anderen Satz MUST verworfen werden.

#### Scenario: Satz von der Uhr abhaken
- **GIVEN** ein aktives Training, nächster offener Satz „Bankdrücken Satz 2 von 4“ mit Vorwert 80 kg × 8
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** steht auf dem iPhone 80 kg × 8 in Satz 2, der Satz gilt als erfasst, und die Uhr zeigt Satz 3

#### Scenario: Kein Vorwert
- **GIVEN** der nächste offene Satz hat keinen Vorwert
- **WHEN** die Uhr den Satz zeigt
- **THEN** ist „Satz erledigt“ nicht verfügbar und die Uhr sagt, dass die Werte am iPhone eingetragen werden

#### Scenario: Satzzeit von der Uhr
- **GIVEN** ein aktives Training, nächster offener Satz mit Vorwert, die Puls-Aufzeichnung ist aus
- **WHEN** der Nutzer um 18:05:30 auf der Uhr „Satz erledigt“ tippt
- **THEN** trägt der Satz 18:05:30 als Satzzeit

#### Scenario: Uhr bei aktivem Vorschlag
- **GIVEN** das iPhone zeigt für Bankdrücken den Vorschlag 80 kg × 9, die letzte Einheit war 80 kg × 8, und die Uhr zeigt „80 kg × 8“
- **WHEN** der Nutzer auf der Uhr „Satz erledigt“ tippt
- **THEN** speichert Satz 1 80 kg × 8
