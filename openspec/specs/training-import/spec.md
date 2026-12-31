# training-import Specification

## Purpose

Trainingspläne und das letzte Training aus Screenshots anderer Apps übernehmen: auslesen, prüfen, gemeinsam speichern.

## Requirements

### Requirement: Pläne aus Screenshots lesen

Die App SHALL aus 1 bis 10 vom Nutzer gewählten Screenshots einen Entwurf aus Plänen und dem letzten Training je Plan erstellen, erst nach „Screenshots auslesen“ und mit KI-Zustimmung des Kontos. Vor der Auswahl MUST sie nennen, dass die Bilder an OpenAI gehen. Der Server MUST Metadaten entfernen, mit `store=false` anfragen, Bilder und Antwort nicht speichern oder protokollieren und Text in Bildern nur als Daten behandeln.

#### Scenario: Plan und Training verbinden
- **GIVEN** ein Bild zeigt den Plan „Push“, ein zweites das letzte Training „Push“ mit Aufwärmsätzen und einem Supersatz
- **WHEN** der Nutzer beide Bilder auslesen lässt
- **THEN** enthält der Entwurf einen Plan „Push“ mit seinem letzten Training, Aufwärmsätzen und Supersatz
- **AND** ein Plan ohne Trainingsbild steht ohne Training im Entwurf

#### Scenario: Zustimmung fehlt
- **GIVEN** das Konto hat der KI-Auswertung nicht zugestimmt
- **WHEN** der Nutzer auf der Seite „Screenshots“ Bilder hinzufügen will
- **THEN** erscheint der Zustimmungsdialog vor der Bildauswahl
- **AND** der Server lehnt einen Import ohne Zustimmung mit 403 ab, ohne Bilder weiterzugeben

#### Scenario: Anzahl der Bilder
- **WHEN** ein Client 0 oder 11 Bilder sendet
- **THEN** antwortet der Server mit 400 und verbraucht keinen Import

#### Scenario: Anweisung im Bild
- **GIVEN** ein Screenshot enthält einen Text mit einer Anweisung an die KI
- **WHEN** der Server ihn auslesen lässt
- **THEN** bleiben Anweisung, Schema und Prüfung der Antwort unverändert

### Requirement: Laden der Bildauswahl sichtbar

Solange die Bildauswahl offen ist oder iOS gewählte Bilder lädt, MUST die Seite „Screenshots“ genau eine Ladeanzeige zeigen. Unter 10 Bildern SHALL sie in der Kachel „+“ stehen, bei 10 Bildern in der Taste „Andere Bilder wählen“, die dann gesperrt ist.

#### Scenario: Andere Bilder bei 10 gewählten
- **GIVEN** 10 Bilder sind gewählt und auf ihnen ist kein Trainingsplan zu erkennen
- **WHEN** der Nutzer „Andere Bilder wählen“ tippt und die Bilder noch laden
- **THEN** zeigt genau diese Taste das Laden
- **AND** VoiceOver liest „Andere Bilder wählen, lädt“

### Requirement: Fehlende Werte bleiben leer

Nicht lesbare oder fehlende Werte MUST leer bleiben und in der Prüfung markiert sein. Ein Datum SHALL nur gelten, wenn im Bild Tag, Monat und Jahr stehen; sonst wählt es der Nutzer. Pfund rechnet Gainer in Kilogramm um; ein Gewicht ohne lesbare Einheit bleibt leer. Ein unvollständiger Satz fehlt nur im Training, der Plan behält seine Satzzahl. Kann der Server ein Bild keinem Plan zuordnen, MUST die Prüfung das betroffene Bild nennen.

#### Scenario: Wiederholungszahl fehlt
- **GIVEN** bei Satz 3 von 3 fehlt im Bild die Wiederholungszahl
- **WHEN** der Nutzer die Übung öffnet
- **THEN** steht bei Satz 3 „Fehlt“
- **AND** bleibt das Feld leer, hat das Training nach der Übernahme 2 Sätze und der Plan 3

#### Scenario: Datum ohne Jahr
- **WHEN** im Bild „Gestern“ oder „17. Dez.“ steht
- **THEN** zeigt die Prüfung „Datum fehlt“
- **AND** „17. Dezember 2026“ wird übernommen

#### Scenario: Pfund
- **WHEN** ein Bild 225 lb zeigt
- **THEN** speichert Gainer 102,06 kg
- **AND** zeigt es 225 ohne Einheit, steht beim Gewicht „Fehlt“

#### Scenario: Bild ohne Plan
- **GIVEN** das dritte Bild zeigt eine Einkaufsliste
- **WHEN** die Prüfung erscheint
- **THEN** steht dort „Bild 3 ließ sich keinem Plan zuordnen.“

### Requirement: Gewählter Beginn bleibt im Entwurf

Wählt der Nutzer im Sheet „Letztes Training“ einen Beginn und schließt mit „Fertig“, MUST dieser Beginn im offenen Entwurf gelten, bis der Nutzer ihn selbst ändert. Ein anderes Datum MUST ihn nicht ändern, auch nicht nach erneutem Öffnen. Ohne eigene Wahl SHALL die App den Beginn weiter zum Datum vorschlagen.

#### Scenario: Datum nach erneutem Öffnen ändern
- **GIVEN** der Nutzer hat den Beginn 18:30 gewählt, „Fertig“ getippt und das Sheet erneut geöffnet
- **WHEN** er ein anderes Datum wählt
- **THEN** bleibt der Beginn 18:30

#### Scenario: Ohne eigene Wahl
- **GIVEN** der Nutzer hat das Sheet mit „Fertig“ geschlossen, ohne den Beginn zu ändern
- **WHEN** er es erneut öffnet und ein anderes Datum wählt
- **THEN** schlägt die App den Beginn zu diesem Datum vor

### Requirement: Übungen zuordnen

Der Entwurf SHALL Übungen dem Katalog zuordnen und den Namen aus dem Bild zeigen, wenn er abweicht. Für nicht zugeordnete MUST der Nutzer eine vorhandene Übung wählen, eine eigene anlegen oder sie weglassen. Jede Zuordnung MUST änderbar sein. Eigene Übungen SHALL erst mit der Übernahme entstehen.

#### Scenario: Übung ohne Treffer
- **GIVEN** eine Übung im Entwurf steht nicht im Katalog und ein Datum fehlt
- **WHEN** der Nutzer die Prüfung sieht
- **THEN** ist die Übernahme gesperrt und darunter steht „Noch offen: 1 Übung, 1 Datum“
- **AND** nach Zuordnen, Anlegen oder Weglassen zählt die Übung nicht mehr als offen

#### Scenario: Eigene Übung mit gleichem Namen
- **GIVEN** der Nutzer hat eine eigene Übung, die wie eine offene Übung im Bild heißt
- **WHEN** der Entwurf entsteht
- **THEN** ist sie ohne Rücksicht auf Groß- und Kleinschreibung zugeordnet, ohne dass ihr Name an den Server ging

#### Scenario: Zuordnung ändern
- **GIVEN** „Bench Press (Barbell)“ ist „Bankdrücken (Langhantel)“ zugeordnet
- **WHEN** der Nutzer die Zeile sieht
- **THEN** nennt sie „Im Bild: Bench Press (Barbell)“ und er kann eine andere Übung wählen

### Requirement: Übernahme nach Prüfung

Vor „Pläne übernehmen“ MUST NOT etwas gespeichert werden; die Taste ist gesperrt, solange eine Übung oder ein Datum offen ist, und nennt den Grund. Die Übernahme SHALL eigene Übungen, neue Pläne am Ende der Liste und je Plan höchstens ein beendetes Training gemeinsam speichern, alles oder nichts, auch bei doppeltem Tippen nur einmal. Bestehende Pläne und Trainings MUST unverändert bleiben. Das Training zählt wie jedes andere.

#### Scenario: Übernehmen
- **GIVEN** ein vollständiger Entwurf mit zwei Plänen und einem Training, auch offline
- **WHEN** der Nutzer doppelt auf „2 Pläne übernehmen“ tippt
- **THEN** stehen beide Pläne einmal am Ende der Liste und das Training einmal im Tagebuch
- **AND** beim Start des Plans erscheinen die Werte des Trainings als Vorwerte, auch wenn ein anderer Plan dieselbe Übung später trainiert hat
- **AND** bestehende Pläne und Trainings sind unverändert

#### Scenario: Speichern scheitert
- **WHEN** das lokale Speichern bei einem der Datensätze scheitert
- **THEN** ist nichts gespeichert und der Entwurf bleibt mit einer Fehlermeldung offen

#### Scenario: Verlassen
- **GIVEN** der Entwurf ist offen
- **WHEN** der Nutzer die Seite verlässt und „Vorschlag verwerfen?“ bestätigt
- **THEN** ist nichts gespeichert und die Outbox ist leer

### Requirement: Kein weggewischter Plan in der Übernahme

Solange ein Plan durch Wischen verschoben ist, MUST die Übernahme gesperrt sein: vom Beginn des Wischens, bis der Plan entfernt ist oder wieder an seinem Platz liegt. Ein weggewischter Plan MUST NOT übernommen werden.

#### Scenario: Tippen beim Hinausgleiten
- **GIVEN** der Vorschlag hat zwei Pläne und der Nutzer hat einen über die Schwelle gewischt und losgelassen
- **WHEN** er die Übernahme tippt, während der Plan noch hinausgleitet
- **THEN** wird nichts übernommen
- **AND** danach enthält der Vorschlag nur den anderen Plan

#### Scenario: Abgebrochenes Wischen
- **GIVEN** der Nutzer hat einen von zwei Plänen nur ein Stück verschoben und losgelassen
- **WHEN** der Plan wieder an seinem Platz liegt
- **THEN** ist die Übernahme frei und enthält beide Pläne

### Requirement: Grenzen und Fehler des Imports

Ein Konto SHALL höchstens 3 Importe je Tag auslesen können, getrennt von den übrigen KI-Funktionen; ein gescheiterter Anbieteraufruf zählt mit. Bei Fehler, Zeitüberschreitung, erschöpfter Grenze oder ohne erkanntes Training MUST die App den Grund nennen und die gewählten Bilder behalten, bis der Nutzer andere gewählt hat. Offline ist „Screenshots auslesen“ gesperrt. Der Import MUST NOT die übrige App blockieren.

#### Scenario: Vierter Import
- **GIVEN** ein Konto hat heute 3 Importe ausgelesen
- **WHEN** es einen vierten startet
- **THEN** antwortet der Server mit 429 ohne Anbieteraufruf und die App zeigt „Für heute sind alle 3 Importe verbraucht. Morgen geht es weiter.“
- **AND** ein zweites Konto und die Mahlzeiten-Schätzung bleiben nutzbar

#### Scenario: Anbieter fällt aus
- **WHEN** der Anbieter scheitert oder nicht rechtzeitig antwortet
- **THEN** nennt die App den Fehler, behält die Bilder und bietet „Erneut versuchen“ an

#### Scenario: Kein Training erkannt
- **WHEN** alle Bilder nur eine Einkaufsliste zeigen
- **THEN** antwortet der Server mit 422 und die App zeigt „Auf den Bildern ist kein Trainingsplan zu erkennen.“

#### Scenario: Abbrechen
- **GIVEN** die Screenshots werden gelesen
- **WHEN** der Nutzer „Abbrechen“ antippt und das Ergebnis danach eintrifft
- **THEN** erscheint es nicht und die Bilder bleiben gewählt

#### Scenario: Offline
- **WHEN** das Gerät offline ist
- **THEN** ist „Screenshots auslesen“ gesperrt und die Seite nennt den Grund
