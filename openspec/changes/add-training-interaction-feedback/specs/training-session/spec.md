## MODIFIED Requirements

### Requirement: Sätze hinzufügen, kopieren, entfernen und umordnen

Der Nutzer SHALL Sätze hinzufügen, einen Satz duplizieren, Sätze entfernen und Sätze innerhalb eines Blocks umordnen können. Ein neuer Satz übernimmt den Typ des vorherigen Satzes. Ein Duplikat erhält eine neue ID und die Werte des Originals direkt dahinter. Ein Satz mit Gewicht, Wiederholungen, RIR oder Notiz MUST erst nach einer Rückfrage mit roter Aktion „Entfernen“ entfernt werden; ein leerer Satz wird sofort entfernt. Jedes Entfernen SHALL mit Lösch-Haptik und der Ansage „Satz N entfernt“ bestätigt werden.

#### Scenario: Satz duplizieren
- **GIVEN** ein Satz 50 kg × 10
- **WHEN** der Nutzer ihn dupliziert
- **THEN** folgt direkt dahinter ein neuer Satz mit eigener ID und 50 kg × 10

#### Scenario: Letzten Satz entfernen
- **GIVEN** ein Block mit genau einem Satz
- **WHEN** der Nutzer diesen Satz entfernt
- **THEN** bleibt der Block ohne Sätze bestehen und kann über „Satz hinzufügen“ wieder befüllt werden

#### Scenario: Satz mit Werten entfernen
- **GIVEN** Satz 2 ist mit 60 kg × 8 eingetragen
- **WHEN** der Nutzer im Satzmenü „Entfernen“ wählt
- **THEN** fragt ein Dialog „Satz 2 entfernen?“, und erst nach „Entfernen“ verschwindet der Satz mit Lösch-Haptik und der Ansage „Satz 2 entfernt“

## ADDED Requirements

### Requirement: Satzlabel übernimmt Vorwerte

Das Satzlabel SHALL eine Trefferfläche von mindestens 44 × 44 pt haben und nur dann tippbar sein, wenn ein Vorwert mindestens ein leeres Feld des Satzes füllen würde; sonst ist es für VoiceOver nur Anzeige. Die Übernahme SHALL mit leichter Haptik und Ansage bestätigt werden.

#### Scenario: Kein Vorwert vorhanden
- **GIVEN** Satz 1 hat keinen Vorwert
- **WHEN** VoiceOver das Satzlabel erreicht
- **THEN** liest es „Satz 1“ ohne Button-Eigenschaft, und ein Tipp ändert nichts

### Requirement: Vollständiger Satz wird bestätigt

Wird ein Satz durch eine Eingabe vollständig, MUST die App leichte Haptik geben, „Übung: Satz N erfasst“ ansagen und den Kreis des Satzlabels in Akzentfarbe füllen.

#### Scenario: Satz wird vollständig
- **GIVEN** Satz 1 von Bankdrücken hat 80 kg und keine Wiederholungen
- **WHEN** der Nutzer 8 Wiederholungen einträgt
- **THEN** gibt die App leichte Haptik, sagt „Bankdrücken: Satz 1 erfasst“ an und füllt den Kreis von Satz 1

### Requirement: Trefferflächen der Übungskarte

Satzlabel, Satzmenü, „Satz hinzufügen“ und die Statistik-Buttons der Übungskarte SHALL mindestens 44 pt groß sein. Bei Textgröße 1,3 und 2 MUST die Satzzeile ohne Überlauf bleiben; Felder und Satzkreis wachsen mit der Schrift.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2
- **WHEN** ein Training mit Satzzeilen angezeigt wird
- **THEN** läuft keine Satzzeile über, und das Satzmenü ist mindestens 44 pt groß

### Requirement: Fehler im Trainingsscreen

Fehler beim Laden oder Speichern eines Trainings SHALL fest über Timer- und Zahlenleiste stehen, nicht oben in der Liste, und angesagt werden. Ist eine Änderung ungespeichert, MUST „Erneut speichern“ angeboten werden; konnte das Training nicht geladen werden, MUST „Erneut laden“ angeboten werden.

#### Scenario: Speichern scheitert weiter unten
- **GIVEN** der Nutzer trägt in der dritten Übung einen Satz ein und das Speichern scheitert
- **WHEN** die Liste weiter unten steht
- **THEN** bleibt die Fehlermeldung mit „Erneut speichern“ über der Timerleiste sichtbar

### Requirement: Ladefehler der Zusammenfassung

Kann die Trainingszusammenfassung nicht geladen werden, SHALL sie „Erneut laden“ und „Fertig“ anbieten, weil das Vollbild keine Zurück-Geste hat. Das erfolgreiche Beenden eines Trainings SHALL mit Erfolgs-Haptik bestätigt werden.

#### Scenario: Zusammenfassung lädt nicht
- **GIVEN** das Lesen des Trainings scheitert
- **WHEN** die Zusammenfassung erscheint
- **THEN** zeigt sie die Fehlermeldung mit „Erneut laden“ und „Fertig“, und „Fertig“ schließt sie

### Requirement: Kennzahlen der Zusammenfassung

Die Kennzahlen Volumen, Sätze und Wdh. SHALL je ein VoiceOver-Element aus Beschriftung und Wert sein und Zahlen mit Tausenderpunkt zeigen.

#### Scenario: Viele Wiederholungen
- **GIVEN** ein Training mit 1234 Wiederholungen
- **WHEN** die Zusammenfassung erscheint
- **THEN** steht „1.234“ unter „Wdh.“, und VoiceOver liest „Wdh. 1.234“

### Requirement: Tagebuchzeilen

Tagebuchzeilen SHALL beim Aufsetzen des Fingers eine Druckrückmeldung zeigen, für VoiceOver ein Button mit Titel, Datum, Dauer und Übungen sein und ihr Kontext-Sheet zusätzlich als Aktion „Aktionen“ anbieten. Übungszeilen SHALL die Satzzahl beschriften („3 Sätze · Bankdrücken“).

#### Scenario: Tagebuchzeile mit VoiceOver
- **GIVEN** ein Training „Push“ mit zwei Übungen
- **WHEN** VoiceOver die Zeile erreicht
- **THEN** liest es Titel, Datum, Dauer und beide Übungen als einen Button und bietet die Aktion „Aktionen“

### Requirement: Sheets im Training

Die Sheets der Übungsauswahl, des Umordnens, des Wiederholens und der Zeitwahl SHALL einen Griff zeigen und sich nach unten wischen lassen. Sheets mit Texteingaben MUST vor dem Verwerfen geänderter Eingaben durch Tippen auf den Hintergrund nachfragen.

#### Scenario: Notiz-Sheet mit Eingabe schließen
- **GIVEN** der Nutzer hat im Notiz-Sheet Text eingegeben
- **WHEN** er auf den Hintergrund tippt
- **THEN** fragt ein Dialog „Änderungen verwerfen?“, und „Weiter bearbeiten“ lässt das Sheet offen

