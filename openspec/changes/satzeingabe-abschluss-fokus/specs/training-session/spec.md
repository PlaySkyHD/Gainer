## ADDED Requirements

### Requirement: Getippter Satz gilt mit Abschluss der Eingabe als erfasst

Wird ein Satz durch Tippen in Kg, Wdh. oder RIR vollständig, MUST er erst als erfasst gelten, wenn die Eingabe abgeschlossen ist: Das Feld verliert den Fokus (weiter, zurück, fertig, Tastatur ausblenden, Statusfeld, Schließen des Trainingsscreens) oder die App geht in den Hintergrund. Erst dann SHALL die App Haptik, Ansage, Haken, Tönung, Pausenvorwahl, Autostart und Signaltaste einmal mit dem endgültigen Wert auslösen. Statusfeld, Uhr und Vorwerte erfassen sofort.

#### Scenario: Mehrstellige Wiederholungen
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und das Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „1“ und „2“ tippt und dann „weiter“ tippt
- **THEN** bleibt die Tastatur bis „weiter“ offen, 12 ist gespeichert, und erst nach „weiter“ kommen genau einmal Haptik und „Bankdrücken: Satz 1 erfasst“, gleichzeitig mit Haken und Tönung

#### Scenario: Ziffer vor dem Verlassen gelöscht
- **GIVEN** Satz 1 hat 80 kg und der Nutzer hat „1“ ins Wdh.-Feld getippt
- **WHEN** er die Ziffer löscht und das Feld mit „fertig“ verlässt
- **THEN** gibt es keine Haptik, keine Ansage und keine Pausenvorwahl, und Satz 1 bleibt offen

#### Scenario: App geht während der Eingabe in den Hintergrund
- **GIVEN** „Timer automatisch starten“ ist an, Satz 1 hat 80 kg und im fokussierten Wdh.-Feld steht 12
- **WHEN** die App in den Hintergrund geht
- **THEN** gilt Satz 1 als erfasst und die Pause läuft; kehrt der Nutzer mit offener Tastatur zurück, hat das Wdh.-Feld weiter den Fokus

#### Scenario: Prozessabbruch vor dem Verlassen
- **GIVEN** Satz 1 hat 80 kg und im fokussierten Wdh.-Feld steht 12
- **WHEN** das Betriebssystem die App beendet, bevor das Feld verlassen wird
- **THEN** sind nach dem Neustart 80 kg × 12 gespeichert, Satz 1 gilt als erfasst, und es gibt keine nachträgliche Haptik oder Ansage

#### Scenario: Aktueller Satz bleibt bis zum Verlassen
- **GIVEN** Bankdrücken Satz 2 von 3 ist der aktuelle Satz mit 80 kg und sein Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt
- **THEN** zeigen Kicker, Jetzt-Karte, Live Activity und Uhr weiter Satz 2, und nach dem Verlassen des Feldes zeigen alle gemeinsam Satz 3

#### Scenario: Statusfeld erfasst sofort
- **GIVEN** Satz 2 zeigt die Vorschläge 80 × 8 und kein Feld ist fokussiert
- **WHEN** der Nutzer auf den Satzstatus tippt
- **THEN** gilt Satz 2 sofort als erfasst, mit Haptik und Ansage

### Requirement: Tastatur bleibt beim Vervollständigen

Ein fokussiertes Zahlenfeld im Training MUST Fokus, Tastatur und Eingabeverbindung behalten, wenn sein Satz vollständig wird, seine Übung nicht mehr die aktive ist, eine Pause startet oder eine abgelaufene Pause in „bereit“ zurückkehrt. Das gilt in allen Farbwelten.

#### Scenario: Letzter Satz einer Übung
- **GIVEN** Satz 2 von 2 hat 80 kg, Satz 1 ist erfasst und das Wdh.-Feld von Satz 2 ist fokussiert
- **WHEN** der Nutzer „1“ tippt
- **THEN** ist die Tastatur sichtbar, das Feld hat eine Eingabeverbindung, und „2“ ergibt 12

#### Scenario: Pause startet automatisch
- **GIVEN** „Timer automatisch starten“ ist an und der Nutzer hat in Satz 1 „1“ ins Wdh.-Feld getippt
- **WHEN** er mit „weiter“ ins RIR-Feld desselben Satzes wechselt und die Pause startet
- **THEN** bleibt die Tastatur offen und das RIR-Feld hat eine Eingabeverbindung

#### Scenario: Abgelaufene Pause
- **GIVEN** eine Pause ist abgelaufen und der nächste Satz hat 80 kg
- **WHEN** der Nutzer „1“ ins Wdh.-Feld tippt und dann „weiter“ tippt
- **THEN** bleibt die Tastatur nach „1“ und nach „weiter“ offen, und die Pause steht danach bereit

#### Scenario: Gewicht und RIR
- **GIVEN** Satz 1 hat 12 Wiederholungen und das Kg-Feld ist fokussiert
- **WHEN** der Nutzer „1“, „2“, „,“ und „5“ tippt
- **THEN** bleibt die Tastatur durchgehend offen und 12,5 kg sind gespeichert

## MODIFIED Requirements

### Requirement: Inline-Satzerfassung ohne Abschluss-Klick

Gewicht und Wiederholungen SHALL direkt in der Satzzeile über eine numerische Tastatur erfasst werden; Komma und Punkt gelten als Dezimaltrennzeichen. Jede gültige Eingabe MUST sofort lokal gespeichert werden. Ein separater Abschluss-Klick je Satz existiert nicht; als erfasst gilt ein getippter Satz mit dem Abschluss der Eingabe, etwa „weiter“ oder „fertig“.

#### Scenario: Satz eintragen
- **GIVEN** ein leerer normaler Satz einer Kraftübung
- **WHEN** der Nutzer „102,5“ ins Gewichtsfeld und „8“ ins Wiederholungsfeld tippt und das Feld verlässt
- **THEN** ist der Satz mit 102,5 kg × 8 lokal gespeichert, für den Sync vorgemerkt und gilt als erfasst

#### Scenario: Ungültige Eingabe
- **GIVEN** eine Satzzeile
- **WHEN** der Nutzer ein negatives Gewicht oder eine nicht ganzzahlige Wiederholungszahl eingibt
- **THEN** wird das Feld als fehlerhaft markiert, der zuletzt gültige Wert bleibt gespeichert und es entsteht keine Outbox-Mutation mit dem ungültigen Wert

#### Scenario: Prozessabbruch nach Eingabe
- **GIVEN** der Nutzer hat 8 Wiederholungen eingetragen und die App bestätigt die Speicherung
- **WHEN** das Betriebssystem die App sofort danach beendet
- **THEN** ist der Wert nach dem Neustart vorhanden

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe erfasst, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen, die Werte ohne Feldfläche auf der erledigten Tönung zeigen und das Statusfeld als gefülltes Signalquadrat mit Tintenhaken zeigen. Die Tönung ist nur in Mitternacht sichtbar. Ein erfasster Satz mit genau den Vorwerten ohne RIR und Notiz SHALL sich per Tipp auf den Haken wieder öffnen, nicht innerhalb von 500 ms nach dem Erfassen, damit ein Doppeltipp ihn nicht sofort zurücknimmt.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt und das Feld verlässt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an und zeigt den Haken von Satz 1 als gefülltes Signalquadrat

#### Scenario: Versehentlich übernommenen Satz wieder öffnen
- **GIVEN** Satz 2 wurde per Statusfeld mit den Vorwerten 80 kg × 8 erfasst
- **WHEN** der Nutzer eine Sekunde später den Haken erneut tippt
- **THEN** ist Satz 2 wieder offen und zeigt 80 kg × 8 als Vorwert

#### Scenario: Fehlerzeile auf der Tönung
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus, auch mit „Kontrast erhöhen“, und ein erfasster Satz
- **WHEN** der Nutzer in sein Gewichtsfeld „abc“ eingibt
- **THEN** steht „Kein gültiges Gewicht“ mit Fehlersymbol auf der Tönung der Zeile und erreicht mindestens 4,5:1

#### Scenario: Haken erst beim Verlassen
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und das Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt, aber im Feld bleibt
- **THEN** zeigt Satz 1 noch keinen Haken und keine Tönung, und es gibt noch keine Haptik

### Requirement: Aktive Übung als Jetzt-Karte

Die Übung mit dem aktuellen Satz (erster offener Satz des laufenden Trainings; ein Satz mit laufender Eingabe gilt bis zu deren Abschluss als offen) SHALL die Jetzt-Karte sein: Kante in Textfarbe, darüber der Kicker „SATZ 3 VON 4“, der Name groß als Überschrift und, solange keine Pause läuft, der Glow. Läuft eine Pause, trägt die Pausenleiste den Glow.

#### Scenario: Aktive Übung als Jetzt-Karte
- **GIVEN** die Farbwelt Mitternacht im Dunkelmodus und Bankdrücken mit drei Sätzen, Satz 1 erledigt
- **WHEN** keine Pause läuft
- **THEN** steht über „Bankdrücken“ der Kicker „SATZ 2 VON 3“ in Mint, die Karte trägt den einzigen Glow des Screens, und VoiceOver liest „Satz 2 von 3“ und „Bankdrücken“ als Überschrift

#### Scenario: Glow wandert ins Pausenfenster
- **GIVEN** die aktive Übung trägt den Glow
- **WHEN** eine Pause startet
- **THEN** trägt die Pausenleiste den Glow und die Übungskarte keinen mehr; nach dem Ende der Pause kehrt er auf die Karte zurück

#### Scenario: Letzter Satz während der Eingabe
- **GIVEN** Bankdrücken mit zwei Sätzen, Satz 1 erledigt, Satz 2 hat 80 kg und sein Wdh.-Feld ist fokussiert
- **WHEN** der Nutzer „8“ tippt
- **THEN** bleibt Bankdrücken die Jetzt-Karte mit „SATZ 2 VON 2“, bis das Feld verlassen wird

### Requirement: Erfasster Satz wählt die Pausenart vor

Wird im aktiven Training ein Satz erstmals erfasst, SHALL die nächste Pause die Art Aufwärmen bei einem Aufwärmsatz und sonst Normal erhalten; ein Dropsatz gilt als Normal. Das MUST ohne Automatik keine Pause starten und eine laufende oder angehaltene Pause unverändert lassen. Korrekturen fertiger Sätze und das Öffnen historischer Trainings wählen nichts vor; „Als Aufwärmsätze eintragen“ wählt höchstens einmal Aufwärmen vor, wenn dabei vollständige Sätze entstanden sind.

#### Scenario: Aufwärmsatz erfasst
- **GIVEN** die Vorgaben 2:00 und 3:00, „Timer automatisch starten“ ist aus und keine Pause läuft
- **WHEN** der Nutzer einen Aufwärmsatz vollständig einträgt
- **THEN** startet keine Pause, und die Timeransicht zeigt 2:00 im Bereit-Zustand

#### Scenario: Arbeitssatz nach Aufwärmen
- **GIVEN** die nächste Pausenart ist Aufwärmen
- **WHEN** der Nutzer einen Arbeitssatz vollständig einträgt
- **THEN** steht 3:00 bereit

#### Scenario: Fertigen Satz korrigieren
- **GIVEN** ein vollständiger Aufwärmsatz und die nächste Pausenart Normal
- **WHEN** der Nutzer dessen Gewicht ändert
- **THEN** bleibt die nächste Pausenart Normal

#### Scenario: Vorwahl erst nach Abschluss der Eingabe
- **GIVEN** die nächste Pausenart ist Normal und ein Aufwärmsatz hat 40 kg
- **WHEN** der Nutzer „5“ ins Wdh.-Feld tippt und im Feld bleibt
- **THEN** bleibt die nächste Pausenart Normal, bis er das Feld verlässt; danach steht Aufwärmen bereit
