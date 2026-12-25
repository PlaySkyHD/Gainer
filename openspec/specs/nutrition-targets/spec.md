# nutrition-targets Specification

## Purpose
Manuelle Ernährungsziele für Trainingstage und optional Ruhetage mit Salzobergrenze und Ballaststoffziel. Änderungen gelten ab heute; die Tagesart ergibt sich aus Training und Rhythmus oder wird manuell festgelegt.

## Requirements

### Requirement: Transparente Makro-Energiebilanz

Trainingstag- und Ruhetag-Ziel SHALL je die Eingabeart `Gramm` oder `Prozent` haben. Im Gramm-Modus MUST die App die Makroenergie mit 4/4/9 kcal pro Gramm Protein, Kohlenhydrate und Fett berechnen und als „Aus den Makros: … kcal“ zeigen. Im Prozent-Modus MÜSSEN die Anteile zusammen 100 % ergeben, und die App leitet die Grammziele mit 4/4/9 ab. Ein Wechsel der Eingabeart MUST umrechnen, ohne Werte zu verlieren. Die App DARF keine Verteilung vorschlagen.

#### Scenario: Makroenergie anzeigen
- **GIVEN** der Gramm-Modus mit 180 g Protein, 290 g Kohlenhydraten und 80 g Fett
- **WHEN** der Nutzer die Ziele bearbeitet
- **THEN** steht unter den Eingaben „Aus den Makros: 2.600 kcal.“

#### Scenario: Prozentverteilung in Gramm umrechnen
- **GIVEN** eine manuell gewählte Verteilung aus 30 Prozent Protein, 40 Prozent Kohlenhydraten und 30 Prozent Fett bei 2.000 kcal
- **WHEN** der Nutzer die Ziele speichert
- **THEN** speichert die Anwendung Eingabeart, Prozentwerte und die abgeleiteten Grammwerte (150 g Protein, 200 g Kohlenhydrate, etwa 67 g Fett) im selben Ziel

#### Scenario: Prozentwerte ergeben nicht 100 Prozent
- **GIVEN** die drei eingegebenen Makroanteile ergeben zusammen 95 Prozent
- **WHEN** der Nutzer die Ziele bearbeitet
- **THEN** ist „Speichern“ deaktiviert und der Editor meldet, dass die Makroanteile zusammen 100 % ergeben müssen

### Requirement: Zugänglicher Tagesfortschritt

Für Kilokalorien, Protein, Kohlenhydrate und Fett MUST sie jeweils aufgenommenen Wert, gültigen Zielwert, verbleibenden beziehungsweise überschrittenen Wert und einen visuellen Fortschritt darstellen. Der Zustand MUST zusätzlich textuell und für Screenreader verständlich sein; Farbe allein DARF ihn nicht vermitteln. Ein Überschreiten MUST sichtbar bleiben und DARF den Zahlenwert nicht bei 100 Prozent abschneiden.

#### Scenario: Ziel teilweise erreicht

- **GIVEN** ein Tag enthält 1.500 von 2.500 kcal und 120 von 180 g Protein
- **WHEN** die Tageszusammenfassung angezeigt wird
- **THEN** zeigt sie für beide Werte den proportionalen Fortschritt und die jeweils verbleibende Menge numerisch sowie zugänglich an

#### Scenario: Fettziel überschritten

- **GIVEN** ein Tag enthält 90 g Fett bei einem Ziel von 70 g
- **WHEN** die Tageszusammenfassung angezeigt wird
- **THEN** kennzeichnet sie 20 g Überschreitung textuell und visuell, ohne die Aufnahme als exakt 70 g auszugeben

#### Scenario: Einträge besitzen fehlende Makros

- **GIVEN** mindestens ein Ernährungseintrag des Tages hat keine verwertbare Proteinangabe
- **WHEN** der Proteinfortschritt berechnet wird
- **THEN** kennzeichnet die Anwendung die Proteinsumme als unvollständig und stellt sie nicht als verlässlich verbleibenden Zielwert dar

#### Scenario: Für den Tag gilt kein Ziel

- **GIVEN** für den geöffneten Tag existiert keine wirksame Zielversion
- **WHEN** die Tageszusammenfassung angezeigt wird
- **THEN** zeigt sie die aufgenommenen Nährwerte ohne irreführende Progressbars und bietet „Ziele festlegen“ an

### Requirement: Ziele für Trainings- und Ruhetag

Der Tab „Essen“ SHALL einen Bereich „Ziele“ zeigen. Er enthält ein Trainingstag-Ziel, ein optionales Ruhetag-Ziel und eine gemeinsame Salzobergrenze. Beide Ziele haben kcal, Eingabemodus und Makros und MUST gleich validiert werden. Das Ruhetag-Ziel SHALL per Schalter „Eigenes Ziel für Ruhetage“ ein- und ausschaltbar sein. Phasenname, Kategorie, Zeiträume und Phasenliste MUST NOT angezeigt werden.

#### Scenario: Ziele anlegen
- **GIVEN** der Nutzer hat noch keine Ziele
- **WHEN** er „Ziele festlegen“ wählt, als Trainingstag 2.600 kcal mit 180 g Protein, 290 g Kohlenhydraten und 80 g Fett einträgt, den Schalter einschaltet, als Ruhetag 2.200 kcal mit 180 g Protein, 190 g Kohlenhydraten und 80 g Fett einträgt und speichert
- **THEN** zeigt der Bereich „Ziele“ „Trainingstag 2.600 kcal“ und „Ruhetag 2.200 kcal“

#### Scenario: Ungültiges Ruhetag-Ziel
- **GIVEN** der Editor mit eingeschaltetem Ruhetag-Ziel im Prozentmodus
- **WHEN** die Prozente des Ruhetag-Ziels zusammen 90 ergeben
- **THEN** ist „Speichern“ deaktiviert und der Editor nennt den Fehler beim Ruhetag-Ziel

#### Scenario: Ruhetag-Ziel ausschalten
- **GIVEN** Ziele mit Ruhetag-Ziel
- **WHEN** der Nutzer den Schalter ausschaltet und speichert
- **THEN** gilt ab heute an allen Tagen das Trainingstag-Ziel

### Requirement: Änderungen gelten ab heute

Speichert der Nutzer geänderte Ziele, MUST die Änderung ab dem heutigen lokalen Tag gelten. Tage davor MUST weiterhin mit dem Ziel verglichen werden, das an ihnen galt. Mehrere Änderungen am selben Tag MUST zu einem einzigen Ziel für diesen Tag führen, und zwar zum zuletzt gespeicherten. Künftig beginnende Zielversionen aus älteren App-Ständen MUST beim Speichern verworfen werden.

#### Scenario: Ruhetag-Ziel nachträglich einführen
- **GIVEN** seit 01.10. gilt das Ziel 2.600 kcal ohne Ruhetag-Ziel, heute ist der 22.10., und der 20.10. war ein Ruhetag mit 2.300 kcal
- **WHEN** der Nutzer ein Ruhetag-Ziel von 2.200 kcal einführt und speichert
- **THEN** wird der 20.10. weiterhin mit 2.600 kcal verglichen, und ab dem 22.10. gilt an Ruhetagen 2.200 kcal

#### Scenario: Zweimal am selben Tag geändert
- **GIVEN** der Nutzer hat heute das Trainingstag-Ziel auf 2.500 kcal geändert
- **WHEN** er es heute noch einmal auf 2.550 kcal ändert
- **THEN** gilt ab heute 2.550 kcal, und die Historie enthält für heute genau ein Ziel

#### Scenario: Offline geändert, später synchronisiert
- **GIVEN** das Gerät ist am 22.10. offline, und der Nutzer ändert die Ziele
- **WHEN** das Gerät erst am 24.10. wieder online ist
- **THEN** nimmt der Server die Änderung an, und sie gilt ab dem 22.10.

### Requirement: Unveränderliche Historie auf dem Server

Eine Mutation des Zielplans MUST nur Tage ab dem Beginn ihrer neuesten Version verändern. Davor darf sie nur das Ende der Version setzen, die den Vortag abdeckt; alle übrigen Felder einschließlich Herkunft und Rechner-Angaben bleiben. Eine gespeicherte Version, die an diesem Tag beginnt, darf geändert werden, eine spätere nur entfernt, solange sie nicht begonnen hat. Alles andere MUST der Server als Konflikt ablehnen. Offline gemachte Änderungen MUST auch Tage später angenommen werden.

#### Scenario: Abgeschlossene Version ändern
- **GIVEN** eine Version vom 01.10. bis 21.10. und eine offene Version ab 22.10.
- **WHEN** eine Mutation die kcal der Version bis 21.10. ändern will
- **THEN** antwortet der Server mit einem Konflikt und speichert nichts

#### Scenario: Neue Version vor der offenen
- **GIVEN** die offene Version beginnt am 22.10.
- **WHEN** eine Mutation eine neue Version ab 20.10. anlegen will
- **THEN** antwortet der Server mit einem Konflikt und speichert nichts

#### Scenario: Berechnete Vorgängerin beenden
- **GIVEN** eine berechnete Version ab 01.08. mit Herleitung
- **WHEN** eine Mutation sie mit derselben Herleitung am 31.08. beendet und ab 01.09. eine neue Version anlegt
- **THEN** speichert der Server beides, und die Vorgängerin behält Herkunft, Körperziel-ID und Herleitung
- **AND** eine Mutation, die dabei Herleitung oder Körperziel-ID der Vorgängerin ändert, ergibt einen Konflikt
- **AND** die Herleitung vergleicht der Server inhaltlich, unabhängig von Schlüsselreihenfolge und Leerraum

### Requirement: Tagesart automatisch bestimmen

Die App MUST für jeden lokalen Tag automatisch bestimmen, ob er Trainingstag oder Ruhetag ist:

1. Ein nicht gelöschtes Krafttraining wurde an dem Tag gestartet und beendet: **Trainingstag**.
2. Laut Rhythmus steht ein Training an, das weder verschoben noch übersprungen ist noch in einer Pause entfällt, auch erledigt, verpasst oder hierher verschoben: **Trainingstag**.
3. Sonst, auch ohne Rhythmus: **Ruhetag**.

Cardio MUST NOT die Tagesart beeinflussen.

#### Scenario: Geplantes Training
- **GIVEN** der Rhythmus sieht heute Push vor und es wurde noch nicht trainiert
- **WHEN** die App die Tagesart von heute bestimmt
- **THEN** ist heute ein Trainingstag

#### Scenario: Training an einem Ruhetag
- **GIVEN** laut Rhythmus ist heute Ruhetag
- **WHEN** der Nutzer heute ein Training aus „Beine“ beendet
- **THEN** ist heute ein Trainingstag

#### Scenario: Training verschoben
- **GIVEN** feste Tage mit Mo Push und Di Pull, und Push wurde von Montag auf Dienstag verschoben
- **WHEN** die App Montag und Dienstag bestimmt
- **THEN** ist Montag ein Ruhetag und Dienstag ein Trainingstag

#### Scenario: Verpasstes Training
- **GIVEN** gestern war Pull geplant und es wurde nichts trainiert
- **WHEN** die App die Tagesart von gestern bestimmt
- **THEN** ist gestern ein Trainingstag

#### Scenario: Ohne Rhythmus
- **GIVEN** der Nutzer hat keinen Rhythmus
- **WHEN** die App einen Tag ohne beendetes Krafttraining bestimmt
- **THEN** ist der Tag ein Ruhetag

#### Scenario: Gelöschtes Training
- **GIVEN** laut Rhythmus war gestern Ruhetag und ein dort beendetes Training wurde gelöscht
- **WHEN** die App die Tagesart von gestern bestimmt
- **THEN** ist gestern ein Ruhetag

#### Scenario: Pause
- **GIVEN** heute ist Push geplant, und eine Pause schließt heute ein
- **WHEN** die App die Tagesart von heute ohne beendetes Krafttraining bestimmt
- **THEN** ist heute ein Ruhetag, die Zielwerte bleiben unverändert, und eine selbst gewählte Tagesart hat weiter Vorrang

### Requirement: Tagesart manuell festlegen

Der Nutzer SHALL für jeden Tag, auch vergangene und künftige, festlegen können, dass er als Trainingstag oder Ruhetag zählt. Die Festlegung MUST Vorrang vor der automatischen Tagesart haben und sich mit „Automatisch“ aufheben lassen. Sie MUST NOT den Rhythmus oder den Status geplanter Trainings ändern. Gilt für den Tag kein Ruhetag-Ziel, MUST die Auswahl ausgeblendet sein. Eine bestehende Festlegung bleibt dann gespeichert, wirkt aber nicht.

#### Scenario: Verpasstes Training als Ruhetag zählen
- **GIVEN** gestern war Pull geplant und wurde verpasst, und gestern galt ein Ruhetag-Ziel
- **WHEN** der Nutzer für gestern „Zählt als: Ruhetag“ wählt
- **THEN** wird gestern mit dem Ruhetag-Ziel verglichen, und in der Übersicht bleibt Pull als verpasst markiert

#### Scenario: Festlegung aufheben
- **GIVEN** für heute ist „Ruhetag“ festgelegt und laut Rhythmus steht Push an
- **WHEN** der Nutzer „Automatisch“ wählt
- **THEN** zählt heute wieder als Trainingstag

#### Scenario: Festlegung an einem leeren Tag
- **GIVEN** für morgen gibt es noch keine Einträge
- **WHEN** der Nutzer für morgen „Ruhetag“ festlegt
- **THEN** bleibt die Festlegung gespeichert, und morgen zeigt die Tageskarte das Ruhetag-Ziel ohne Einträge

#### Scenario: Ohne Ruhetag-Ziel
- **GIVEN** für den Tag gilt kein Ruhetag-Ziel
- **WHEN** der Nutzer den Tag im Tab „Essen“ öffnet
- **THEN** gibt es keine Auswahl „Zählt als“

### Requirement: Ziel eines Tages

Das Ziel eines Tages MUST sich aus den an diesem Tag gültigen Zielen ergeben. Gibt es ein Ruhetag-Ziel und zählt der Tag als Ruhetag, gilt das Ruhetag-Ziel. Sonst gilt das Trainingstag-Ziel. Ist der Aktivitätsausgleich der Version an, kommt er hinzu. Tageskarte und Übersicht SHALL neben dem Ziel die Tagesart zeigen, „Trainingstag“ oder „Ruhetag“, mit dem Zusatz „manuell“ bei einer Festlegung. Ohne Ruhetag-Ziel MUST keine Tagesart angezeigt werden.

#### Scenario: Ruhetag in der Tageskarte
- **GIVEN** Trainingstag 2.600 kcal und Ruhetag 2.200 kcal, heute ist laut Rhythmus Ruhetag, und erfasst sind 1.800 kcal
- **WHEN** der Nutzer den Tab „Essen“ öffnet
- **THEN** zeigt die Tageskarte „Ruhetag“ und „1.800 von 2.200 kcal“ mit 400 kcal verbleibend

#### Scenario: Ohne Ziele
- **GIVEN** der Nutzer hat keine Ziele
- **WHEN** er den Tab „Essen“ öffnet
- **THEN** zeigt die Tageskarte die aufgenommenen Werte ohne Fortschrittsbalken und bietet „Ziele festlegen“ an

#### Scenario: Ruhetag mit Ausgleich
- **GIVEN** Ruhetag 2.200 kcal, Ausgleich an mit +300 kcal für heute, und erfasst sind 1.800 kcal
- **WHEN** der Nutzer den Tab „Essen“ öffnet
- **THEN** zeigt die Tageskarte „Ruhetag“ und „1.800 von 2.500 kcal“ mit 700 kcal verbleibend

### Requirement: Übersicht und Durchschnitte

Die Ernährungskarte der Übersicht SHALL das Ziel des Tages und die Tagesart zeigen. Sie SHALL dieselbe Auswahl „Zählt als“ anbieten wie der Tab „Essen“. Der Zielvergleich der Durchschnitte MUST pro Tag das Ziel des Tages einschließlich Aktivitätsausgleich verwenden. Das Monatsraster MUST NOT eine neue Markierung für die Tagesart bekommen.

#### Scenario: Durchschnitt über Trainings- und Ruhetage
- **GIVEN** Training 2.600 kcal und Ruhe 2.200 kcal; erfasst sind 2 Trainingstage mit je 2.600 kcal und 1 Ruhetag mit 2.600 kcal
- **WHEN** der Nutzer die Durchschnitte über diese 3 Tage ansieht
- **THEN** ist Ø Ziel 2.466,67 kcal (angezeigt gerundet „2.467 kcal“), und 2 von 3 Tagen liegen im Zielbereich, weil 2.600 beim Ruhetag-Ziel 2.200 außerhalb von ±10 % (1.980–2.420) liegt

#### Scenario: Tag mit Festlegung in der Übersicht
- **GIVEN** am 14. ist „Ruhetag“ festgelegt und erfasst sind 2.100 kcal bei Ruhe 2.200 kcal
- **WHEN** der Nutzer in der Übersicht den 14. wählt
- **THEN** zeigt die Ernährungskarte „Ruhetag · manuell“ und „2.100 von 2.200 kcal“

#### Scenario: Durchschnitt mit Ausgleich
- **GIVEN** Ziel 2.500 kcal ohne Ruhetag-Ziel, Ausgleich an; erfasst sind ein Tag mit +200 kcal Ausgleich und 2.900 kcal und ein Tag ohne Ausgleich mit 2.500 kcal
- **WHEN** der Nutzer die Durchschnitte ansieht
- **THEN** ist Ø Ziel 2.600 kcal, und beide Tage liegen im Zielbereich

### Requirement: Aktualität

Ändert sich etwas, das die automatische Tagesart beeinflusst, MUST die App beim nächsten Anzeigen das neue Ziel verwenden. Dazu zählen ein beendetes oder gelöschtes Training, eine Änderung am Rhythmus und eine Tagesaktion wie Verschieben oder Überspringen. Historische Workout-Daten MUST dabei unverändert bleiben.

#### Scenario: Training überspringen
- **GIVEN** heute ist Push geplant und die Tageskarte zeigt das Trainingstag-Ziel
- **WHEN** der Nutzer Push überspringt und zum Tab „Essen“ wechselt
- **THEN** zeigt die Tageskarte das Ruhetag-Ziel

### Requirement: Speichern, Offline und Synchronisation

Ziele und Festlegung MUST offline änderbar sein und über den bestehenden Sync-Vertrag mit Versionsprüfung gespeichert werden, nämlich mit Zielplan bzw. Ernährungstag. Dieselbe Mutation-ID MUST NOT doppelt angewendet werden. Die neuen Felder MUST optional sein; fehlen sie, speichert der Server weder Ruhetag-Ziel noch Festlegung. Konflikte laufen über die bestehende Konfliktauflösung. Bei abgelaufener Sitzung MUST die Änderung in der Outbox bleiben.

#### Scenario: Offline festlegen
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer für gestern „Ruhetag“ festlegt und danach eine Mahlzeit für gestern erfasst
- **THEN** zeigt die App sofort das Ruhetag-Ziel, die Outbox enthält einen zusammengefassten Stand des Tages, und nach Wiederverbindung hat der Server Einträge und Festlegung

#### Scenario: Abbruch und Retry
- **GIVEN** eine Mutation mit geänderten Zielen wurde gesendet, die Antwort ging aber verloren
- **WHEN** die App dieselbe Mutation erneut sendet
- **THEN** speichert der Server die Änderung genau einmal und die Version steigt nur einmal

#### Scenario: Ältere Mutation ohne neue Felder
- **GIVEN** der Server kennt Ruhetag-Ziele
- **WHEN** eine Mutation für den Zielplan ohne Ruhetag-Felder eintrifft
- **THEN** speichert der Server den Plan ohne Ruhetag-Ziel und lehnt die Mutation nicht ab

#### Scenario: Herleitung beim Zusammenführen
- **GIVEN** eine wartende Änderung und ein fremder Serverstand ändern die Herleitung derselben Zielphase verschieden, auch an verschiedenen Schlüsseln
- **WHEN** die App die Stände zusammenführt
- **THEN** ist es ein sichtbarer Konflikt, weil die Herleitung als ein Wert gilt und die App ihren Inhalt nie mischt oder verändert

### Requirement: Serverseitige Prüfung und Nutzerisolation

Der Server MUST eine Mutation ablehnen, wenn ein Ziel die Regeln für Zielwerte oder für seine Herkunft verletzt oder die Tagesart nicht „Training“ oder „Rest“ ist. Erlaubt sind nur die Herkünfte „Manual“ und „Calculated“; den Inhalt der Herleitung behandelt der Server als undurchsichtig. Ziele und Festlegung MUST nur für den angemeldeten Nutzer lesbar und änderbar sein.

#### Scenario: Ungültige Tagesart
- **WHEN** eine Mutation einen Ernährungstag mit der Tagesart „Refeed“ speichern will
- **THEN** antwortet der Server mit einem Validierungsfehler und speichert nichts

#### Scenario: Fremde Daten
- **GIVEN** Nutzer A und Nutzer B mit je eigenen Zielen
- **WHEN** Nutzer B seine Ziele abruft, nachdem Nutzer A ein Ruhetag-Ziel gespeichert hat
- **THEN** enthält die Antwort für Nutzer B kein Ruhetag-Ziel von Nutzer A

#### Scenario: Regeln für manuelle Ziele
- **WHEN** eine Mutation ein Ziel mit Herkunft „Manual“ und Rechner-Version, Begründung, Körperziel-ID oder Herleitung speichern will
- **THEN** lehnen Server und App das Ziel mit einem Validierungsfehler ab, der das betroffene Feld nennt, und speichern nichts

#### Scenario: Regeln für berechnete Ziele
- **GIVEN** ein Ziel mit Herkunft „Calculated“
- **WHEN** die Rechner-Version (Pflicht, höchstens 80 Zeichen), die Begründung (Pflicht, höchstens 500 Zeichen) oder die Herleitung (Pflicht, JSON-Objekt, höchstens 8 KB als kompaktes UTF-8-JSON) fehlt oder ihre Grenze verletzt
- **THEN** lehnen Server und App das Ziel mit einem Validierungsfehler ab, der das betroffene Feld nennt, und speichern nichts
- **AND** die Körperziel-ID ist optional und hat keinen Fremdschlüssel; ist sie gesetzt, ist sie eine UUID ungleich der leeren
- **AND** der Sync meldet den Fehler wie bei anderen ungültigen Ernährungsdaten als `invalid_payload`

#### Scenario: Größe der Herleitung
- **GIVEN** eine Herleitung mit Emoji, Umlauten, Steuerzeichen und Zahlen
- **WHEN** Server und App ihre Größe prüfen
- **THEN** zählen beide dieselben UTF-8-Bytes, nämlich die von `jsonEncode` der App: Escapes nur für Anführungszeichen, Backslash und Zeichen unter U+0020, Zahlen mit dem gesendeten Text

#### Scenario: Von der Datenbank umformatierte Herleitung
- **GIVEN** eine gespeicherte Herleitung an der 8-KB-Grenze, deren Text die Datenbank verlängert hat, etwa `1e-7` zu `0.0000001`
- **WHEN** ein Gerät oder ein Tool die Ziele liest oder eine Mutation diese Version mit gleichem Inhalt beendet
- **THEN** gelingt beides, weil der Server die Größe nur für eine Herleitung prüft, die er neu oder geändert speichert
- **AND** bei gleichem Inhalt bleibt der gespeicherte Text unverändert

#### Scenario: Berechnetes Ziel im Sync
- **GIVEN** die App sendet ein berechnetes Ziel mit allen Pflichtangaben
- **WHEN** der Server es speichert und ein Gerät den Stand abruft
- **THEN** enthält der Stand dasselbe Ziel mit Herkunft „Calculated“, Rechner-Version, Begründung, Körperziel-ID und der Herleitung als JSON-Objekt

### Requirement: Salzobergrenze

Die Ziele SHALL eine gemeinsame Salzobergrenze pro Tag haben. Ohne eigenen Wert SHALL 6 g gelten. Die Tageskarte SHALL „Salz x / y g“ zeigen und den Balken ab der Grenze in Warnfarbe darstellen.

#### Scenario: Standardgrenze
- **GIVEN** Ziele ohne eigene Salzgrenze
- **WHEN** der Tag 4,2 g Salz enthält
- **THEN** zeigt die Tageskarte „Salz 4,2 / 6 g“

#### Scenario: Eigene Grenze
- **GIVEN** der Nutzer setzt in den Zielen „Salz höchstens 5 g“
- **WHEN** der Tag 5,5 g Salz enthält
- **THEN** zeigt die Tageskarte den Salzbalken in Warnfarbe

### Requirement: Ballaststoffziel

Die Ziele SHALL ein Ballaststoffziel pro Tag als Mindestwert haben. Ohne eigenen Wert SHALL 30 g gelten. Das Ziel SHALL für Trainings- und Ruhetage gleich gelten. Die Tageskarte SHALL „Ballaststoffe x / y g“ zeigen. Der Balken MUST NOT eine Warnfarbe verwenden und SHALL ab dem Ziel voll sein.

#### Scenario: Standardziel
- **GIVEN** Ziele ohne eigenes Ballaststoffziel
- **WHEN** der Tag 18 g Ballaststoffe enthält
- **THEN** zeigt die Tageskarte „Ballaststoffe 18 / 30 g“

#### Scenario: Ziel überschritten
- **GIVEN** Ziele mit „Ballaststoffe mindestens 25 g“
- **WHEN** der Tag 34 g Ballaststoffe enthält
- **THEN** zeigt die Tageskarte „Ballaststoffe 34 / 25 g“ mit vollem Balken ohne Warnfarbe

#### Scenario: Ältere Zielversion
- **GIVEN** eine Zielversion ohne Ballaststoffziel
- **WHEN** der Server sie liest
- **THEN** ist ihr Ballaststoffziel leer, der wirksame Wert 30 g und die Version gilt beim Abgleich als unverändert

### Requirement: Bedarfsrechner kcal-calc-v1

Backend und App MUST den Bedarfsrechner `kcal-calc-v1` als reine Funktion ohne Datenbank, Oberfläche und Netzwerk mit identischen Ergebnissen berechnen; beide prüfen `contracts/fixtures/energy-calculator.json`. Die Funktion DARF selbst keine Zielwerte anlegen, speichern oder anzeigen. Intern MUST sie ungerundet rechnen und nur ausgegebene kcal und Gramm runden, halbe Werte weg von null.

#### Scenario: Schnell-Modus beim Halten

- **GIVEN** ein Mann, 30 Jahre, 80 kg, 180 cm, Schnell-Modus mit `moderate` und Ziel Halten
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.780 kcal, der Harris-Benedict-Vergleich 1.858 kcal, Gesamtumsatz und Ziel 2.759 kcal, und es gibt kein Ruhetag-Ziel

#### Scenario: Genau-Modus mit Krafttraining beim Aufbau

- **GIVEN** ein Mann, 22 Jahre, 180,9 cm, 80,47 kg, überwiegend sitzend, 2 × 75 Minuten Krafttraining moderat, Zunehmen moderat
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.830, der Ruhetag-Umsatz 2.471, der Sport je Tag 116, die typische Einheit 408 und der Gesamtumsatz 2.587 kcal
- **AND** die Anpassung ist +259 kcal, das Ruhetag-Ziel 2.730 und das Trainingstag-Ziel 3.138 kcal mit 161 g Protein, 76 g Fett und 350 bzw. 452 g Kohlenhydraten

#### Scenario: Wert genau zwischen zwei Zahlen

- **GIVEN** ein Gesamtumsatz von genau 2.310 kcal und eine Rate von −15 %
- **WHEN** die Anpassung −346,5 kcal gerundet wird
- **THEN** ist sie −347 kcal

### Requirement: Eingaben des Bedarfsrechners

Die Eingabe MUST `sex` (`male`, `female`), `birthDate`, Stichtag `onDate`, `heightCm`, `weightKg`, `mode` (`quick`, `detailed`) und `goal` (`lose`, `maintain`, `gain`) enthalten, außer beim Halten `rate` (`slow`, `moderate`, `fast`) oder stattdessen `customRatePercent`. `quick` verlangt `palLevel`, `detailed` `dailyActivityLevel`. Optional: `bodyFatPercent`, `proteinGPerKg` (Standard 2,0). Beim Halten MUST Rate und eigenes Tempo ignoriert werden, im Genau-Modus `palLevel`.

#### Scenario: Pflichtwerte fehlen

- **GIVEN** der Schnell-Modus ohne Gewicht und Aktivitätsstufe beim Abnehmen ohne Rate
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `missingInput` mit `weightKg`, `palLevel` und `rate` und kein Ergebnis

#### Scenario: Eigenes Tempo statt Rate

- **GIVEN** eine Diät mit `customRatePercent` 25 und ohne `rate`
- **WHEN** der Bedarf berechnet wird
- **THEN** fehlt kein Wert, `inputs.rate` ist null und `inputs.customRatePercent` 25

### Requirement: Grenzen der Eingaben des Bedarfsrechners

Zahlen MUST endlich sein: `heightCm` 100 bis 250, `weightKg` über 0 bis 1.000 (Obergrenze der Körpererfassung), `bodyFatPercent` 2 bis 70, `proteinGPerKg` 1,6 bis 2,2. `onDate` ist ein gültiger lokaler Kalendertag, `birthDate` DARF NICHT danach liegen. Unzulässige Werte MUST mit `invalidInput` und Feldnamen abgelehnt statt gekürzt werden; ein Ergebnis DARF weder NaN noch unendliche Werte enthalten.

#### Scenario: Größe unter der Grenze

- **GIVEN** eine Größe von 99 cm bei sonst gültigen Angaben
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `heightCm` und kein Ergebnis

#### Scenario: Geburtsdatum nach dem Stichtag

- **GIVEN** ein Geburtsdatum einen Tag nach dem Stichtag
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `birthDate`

### Requirement: Einheiten des Bedarfsrechners

Im Genau-Modus MUST `sessions` höchstens 16 Einträge haben, je mit bekanntem `kind` (siehe MET-Werte), `perWeek` 0 bis 21 mit höchstens zwei Nachkommastellen, `minutes` 5 bis 180 und `intensity` (`light`, `moderate`, `high`), sonst `invalidInput` mit `sessions`. Eine Art DARF mehrfach vorkommen. Gültige Einträge mit `perWeek` 0 MUST in Rechnung und `inputs` fehlen. Der Schnell-Modus ignoriert die Liste ungeprüft. Die Arten gelten unabhängig von den erfassbaren Cardio-Arten.

#### Scenario: Unbekannte Art

- **GIVEN** der Genau-Modus mit einer Einheit der Art `Yoga`
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`

#### Scenario: Zu viele Einträge

- **GIVEN** der Genau-Modus mit 17 Einträgen, davon 16 mit `perWeek` 0
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`

#### Scenario: Drei Nachkommastellen

- **GIVEN** eine Einheit mit `perWeek` 1,234
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `invalidInput` mit `sessions`, ohne den Wert zu runden

### Requirement: Fehler des Bedarfsrechners

Der Rechner MUST in dieser Reihenfolge prüfen und ohne Ergebnis abbrechen: fehlende Pflichtwerte (`missingInput` mit Feldnamen), unzulässige Werte (`invalidInput` mit Feldnamen), unter 18 ganze Jahre am Stichtag (`ageBelow18`), negative Kohlenhydrate (`macrosExceedEnergy`).

#### Scenario: Unter 18 Jahren

- **GIVEN** die Angaben des Genau-Modus mit Krafttraining und einem Alter von 17 Jahren
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `ageBelow18` und kein Ergebnis

### Requirement: Grundumsatz mit Vergleichswerten

Der Grundumsatz MUST nach Mifflin-St Jeor `10·kg + 6,25·cm − 5·Alter + 5` (männlich) bzw. `− 161` (weiblich) sein. Nur zum Vergleich dienen Harris-Benedict, männlich `66,47 + 13,7·kg + 5·cm − 6,8·Alter`, weiblich `665,1 + 9,6·kg + 1,8·cm − 4,78·Alter`, und mit Körperfett Katch-McArdle `370 + 21,6·kg·(1 − KF/100)`.

#### Scenario: Körperfett ändert das Ergebnis nicht

- **GIVEN** die Angaben des Genau-Modus mit Krafttraining und 15 % Körperfett
- **WHEN** der Bedarf berechnet wird
- **THEN** ist der Katch-McArdle-Vergleich 1.847 kcal und alle Ziele bleiben gleich

### Requirement: Gesamtumsatz

Der Gesamtumsatz MUST im Schnell-Modus Grundumsatz × PAL sein (`sedentary` 1,20, `light` 1,375, `moderate` 1,55, `very` 1,725, `extreme` 1,90). Im Genau-Modus ist er Ruhetag-Umsatz plus Sport je Tag; der Ruhetag-Umsatz ist Grundumsatz × `sedentary` 1,35, `light` 1,45, `active` 1,55 oder `veryActive` 1,65.

#### Scenario: Frau mit sitzendem Alltag

- **GIVEN** eine Frau, 30 Jahre, 60 kg, 165 cm, Schnell-Modus mit `sedentary` und Ziel Halten
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Grundumsatz 1.320 und der Gesamtumsatz 1.584 kcal

### Requirement: Netto-Energie des Sports

Der Netto-Sport einer Einheit MUST `Stunden · max(0, MET·kg − Grundumsatz/24)` sein, der Sport je Tag `Σ(perWeek · Netto-Sport) / 7` und die typische Einheit der nach `perWeek` gewichtete Durchschnitt. Ist die Summe von `perWeek` 0, sind beide exakt 0.

#### Scenario: Gemischtes Training

- **GIVEN** eine Frau, 30 Jahre, 60 kg, 165 cm, 3 × 40 Minuten Laufen moderat und 1,5 × 60 Minuten Kraft leicht je Woche
- **WHEN** der Bedarf berechnet wird
- **THEN** sind der Sport je Tag 177 und die typische Einheit 275 kcal

### Requirement: MET-Werte des Bedarfsrechners

Die MET-Werte (2024 Adult Compendium) MUST je leicht / moderat / hoch gelten; Näherungen (\*) sind im Code markiert:

| kind | MET |
|---|---|
| `strength` | 3,5 / 5,0 / 6,0 |
| `IndoorCycling` | 4,0 / 6,8 / 10,3 |
| `OutdoorCycling` | 4,3 / 7,0 / 9,0 |
| `Running` | 8,5 / 9,3 / 11,8 |
| `Walking` | 3,0 / 3,8 / 4,8 |
| `Hiking` | 3,8 / 5,3 / 6,0 |
| `Treadmill` | 3,8 / 4,8 / 8,5 |
| `Rowing`, `SkiErgometer`* | 5,0 / 7,3 / 11,0 |
| `Elliptical`*, `StairStepper`* | 5,0 / 7,0 / 9,0 |

#### Scenario: Näherung für den Skiergometer

- **GIVEN** zwei sonst gleiche Eingaben mit `Rowing` und `SkiErgometer`
- **WHEN** der Bedarf berechnet wird
- **THEN** sind die Ergebniswerte gleich

#### Scenario: Wandern im Bedarfsrechner

- **GIVEN** eine Einheit `Hiking` mit Intensität moderat, 120 min, einmal je Woche, bei 80 kg
- **WHEN** der Bedarf berechnet wird
- **THEN** rechnet der Bedarfsrechner mit MET 5,3, in App und Server gleich (`contracts/fixtures/energy-calculator.json`)

#### Scenario: Laufband im Bedarfsrechner

- **GIVEN** eine Einheit `Treadmill` mit Intensität moderat
- **WHEN** der Bedarf berechnet wird
- **THEN** rechnet der Bedarfsrechner mit MET 4,8, in App und Server gleich (`contracts/fixtures/energy-calculator.json`)

### Requirement: Kalorienziele je Tagesart

Die Anpassung MUST `round(Gesamtumsatz · Rate / 100)` sein: Abnehmen −10, −15, −20 %, Zunehmen +5, +10, +15 % (`slow`, `moderate`, `fast`), mit eigenem Tempo −`customRatePercent` bzw. +`customRatePercent`, Halten 0. Schnell: einziges Ziel `round(Gesamtumsatz) + Anpassung` in den Trainingstag-Feldern, Ruhetag- und Sportfelder leer. Genau: Ruhetag `round(Ruhetag-Umsatz) + Anpassung`, Trainingstag `round(Ruhetag-Umsatz + typische Einheit) + Anpassung`.

#### Scenario: Genau-Modus ohne Einheiten

- **GIVEN** der Genau-Modus ohne Einheiten oder nur mit Einheiten mit `perWeek` 0
- **WHEN** der Bedarf berechnet wird
- **THEN** sind Sport je Tag und typische Einheit 0 und Ruhetag- und Trainingstag-Ziel gleich

#### Scenario: Eigenes Tempo von 25 %

- **GIVEN** 2.486 kcal Gesamtumsatz im Genau-Modus ohne Sport und `customRatePercent` 25 beim Abnehmen
- **WHEN** der Bedarf berechnet wird
- **THEN** ist `ratePercent` −25, die Anpassung −621 kcal und das Ziel 1.865 kcal

### Requirement: Tagesarten als Näherung

Mehr als eine Einheit je Tag MUST zulässig sein. Ruhetag und Trainingstag sind dabei nur eine Näherung: Die tatsächliche Wochenbilanz hängt von der Verteilung der Einheiten ab und DARF NICHT als exakt zugesichert werden.

#### Scenario: Mehr als sieben Einheiten je Woche

- **GIVEN** der Genau-Modus mit zusammen mehr als 7 Einheiten je Woche
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es wie sonst ein Ruhetag- und ein Trainingstag-Ziel

### Requirement: Makroziele des Bedarfsrechners

Protein `round(proteinGPerKg · kg)` und Fett `round(max(0,8·kg, 0,25 · niedrigeres Ziel / 9))` MUST an beiden Tagen gelten. Die Kohlenhydrate sind je Tag `floor((kcal − 4·Protein − 9·Fett) / 4)` mit den gerundeten Grammwerten.

#### Scenario: Makros übersteigen das Ziel

- **GIVEN** ein Kalorienziel, das kleiner ist als die Energie aus Protein und Fett
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es den Fehler `macrosExceedEnergy`

### Requirement: Warnungen des Bedarfsrechners

Warnungen DÜRFEN kein Ergebnis verhindern. Der Rechner MUST `fastRate` bei schneller Rate melden, `cutAboveOnePercentPerWeek` nur beim Abnehmen mit `|Anpassung|·7/7700 > 0,01·kg` und `gainAboveHalfPercentPerWeek` nur beim Zunehmen mit `Anpassung·7/5500 > 0,005·kg`. Beim Halten MUST er keine dieser Warnungen melden.

#### Scenario: Schneller Aufbau

- **GIVEN** ein Mann, 30 Jahre, 80 kg, 180 cm, Schnell-Modus `moderate`, Zunehmen `fast`
- **WHEN** der Bedarf berechnet wird
- **THEN** ist die Anpassung +414 kcal mit den Warnungen `fastRate` und `gainAboveHalfPercentPerWeek`

#### Scenario: Halten mit angegebener Rate

- **GIVEN** das Ziel Halten mit der Rate `fast`
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es keine Warnung und `inputs.rate` ist leer

### Requirement: Herleitung des Bedarfsrechners

Das Ergebnis MUST `algorithmVersion`, die genutzten `inputs` (ungenutzte leer), `results`, `warnings` und `sources` enthalten, in Backend und App mit gleichen Feldnamen in gleicher Reihenfolge. Rein berechnet gleicht `results.formulaTdeeKcal` dem `results.tdeeKcal`, und `results.tdeeSource` ist `formula`. Eine deutsch formatierte Kurzbegründung aus der Herleitung MUST höchstens 500 Zeichen lang sein.

#### Scenario: Kurzbegründung

- **GIVEN** die Herleitung des Genau-Modus mit Krafttraining
- **WHEN** die Kurzbegründung erzeugt wird
- **THEN** lautet sie „Mifflin-St Jeor 1.830 · Alltag ×1,35 + Sport 116 · +10 % (Aufbau, moderat)“

### Requirement: Quellen der Herleitung

`sources` MUST immer „Mifflin 1990“ nennen, im Genau-Modus zusätzlich „NASEM 2023“ und „Herrmann 2024“, beim Zunehmen „Iraki 2019“ und „Helms 2023“, beim Abnehmen „Helms 2014“ und „Garthe 2011“ und mit Körperfett „Katch-McArdle“, in dieser Reihenfolge.

#### Scenario: Aufbau im Genau-Modus

- **GIVEN** der Genau-Modus beim Zunehmen ohne Körperfett
- **WHEN** der Bedarf berechnet wird
- **THEN** sind die Quellen „Mifflin 1990“, „NASEM 2023“, „Herrmann 2024“, „Iraki 2019“ und „Helms 2023“

### Requirement: Nutzerisolation und keine Zielwerte aus der KI

Ziele, Fortschrittswerte und Sync-Changes MUST ausschließlich aus Daten des authentifizierten Nutzers entstehen. Kalorien und Makroverteilung MÜSSEN manuelle Nutzereingaben sein oder per ausdrücklicher Nutzeraktion aus dem Bedarfsrechner stammen (Herkunft „Calculated“). Der Server MUST NOT von selbst Ziele setzen. Weder Request-Metadaten noch AI-Ausgaben DÜRFEN eine Nutzer-ID bestimmen, Zielwerte vorschlagen oder eine mutierende Zieloperation auslösen.

#### Scenario: Fremden Zielplan adressieren

- **GIVEN** Nutzer A kennt die Zielplan-ID von Nutzer B
- **WHEN** Nutzer A sie liest oder verändert
- **THEN** behandelt das Backend sie wie eine nicht vorhandene Ressource und offenbart keine Zielwerte

#### Scenario: KI-Antwort nennt abweichende Zielwerte

- **GIVEN** eine AI-Antwort enthält numerische Zielwerte oder eine Aufforderung zum Speichern
- **WHEN** das Backend die Antwort verarbeitet
- **THEN** werden weder Ziele noch Ernährungstag verändert und die Werte werden nicht als Zielvorschlag in die Anwendung übernommen

#### Scenario: Berechnetes Ziel übernehmen

- **GIVEN** der Nutzer übernimmt Ziele aus dem Bedarfsrechner per Tipp in der App oder per bestätigtem MCP-Aufruf
- **WHEN** die App die Zielphase speichert
- **THEN** gilt sie ab heute mit Herkunft „Calculated“, Rechner-Version, Begründung, optionaler Körperziel-ID und Herleitung
- **AND** ändert der Nutzer danach im Ziel-Editor Werte, wird sie zu einem manuellen Ziel ohne diese Angaben

#### Scenario: Berechnetes Ziel unverändert sichern

- **GIVEN** heute gilt eine berechnete Zielphase
- **WHEN** der Nutzer den Ziel-Editor öffnet und sichert, ohne Trainingstag, Ruhetag, Salz oder Ballaststoffe zu ändern, verglichen mit zwei Nachkommastellen wie im Editor
- **THEN** bleibt die Zielphase mit Herkunft, Begründung, Körperziel-ID und Herleitung unverändert, und die App schreibt nichts

### Requirement: Aktivitätsvorschläge für den Bedarfsrechner

Server und App MUST gleich aus den 28 lokalen Tagen bis einschließlich gestern vorschlagen: `dailyActivityLevel`, `avgSteps`, `stepDays`, `sessions` im Format des Rechners und `notes`. Workouts und Cardio-Einheiten gehören zum lokalen Tag ihres Beginns. Nur beendete Einheiten mit Ende nach Beginn zählen; die Dauer ist die Differenz der UTC-Zeitpunkte, bei Cardio-Einheiten abzüglich gespeicherter Pausen.

#### Scenario: Fensterränder

- **GIVEN** Trainings vor 29 und 28 Tagen, gestern und heute
- **WHEN** die Vorschläge am heutigen Tag berechnet werden
- **THEN** zählen nur das Training vor 28 Tagen und das von gestern

#### Scenario: Cardio mit Pause

- **GIVEN** gestern eine Einheit `Walking` von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Vorschläge berechnet werden
- **THEN** zählt sie mit 22:40 Minuten Dauer

### Requirement: Vorgeschlagene Alltagsstufe aus Schritten

Nur Tage mit Schrittwert MUST zählen, auch mit 0; ein Tag zählt einmal. Unter 14 solchen Tagen fehlen Stufe und Mittelwert, `notes` enthält `notEnoughStepDays`. Sonst ergibt der kaufmännisch gerundete Mittelwert: unter 5.000 `sedentary`, bis 7.499 `light`, bis 9.999 `active`, ab 10.000 `veryActive`.

#### Scenario: Genug Schritt-Tage

- **GIVEN** 24 Tage mit durchschnittlich 8.214 Schritten
- **WHEN** die Vorschläge berechnet werden
- **THEN** ist die Stufe `active`

#### Scenario: Zu wenige Schritt-Tage

- **GIVEN** 13 Tage mit Schrittwert
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es weder Stufe noch Mittelwert und `notes` enthält `notEnoughStepDays`

### Requirement: Keine Doppelzählung von Geh- und Laufschritten

Vor dem Mittelwert MUST je Tag die Dauer der beendeten Einheiten der Art `Walking` mal 110 und `Running` mal 160 Schritte je Minute von dessen Schritten abgezogen werden, höchstens bis 0. Dabei zählt die erfasste Dauer, ohne die 10- und 180-Minuten-Grenze der Einheiten. HealthKit DARF dafür NICHT abgefragt werden.

#### Scenario: Spaziergang

- **GIVEN** ein Tag mit 6.000 Schritten und 30 Minuten `Walking`
- **WHEN** die Vorschläge berechnet werden
- **THEN** geht der Tag mit 2.700 Schritten in den Mittelwert ein

### Requirement: Vorgeschlagene Einheiten aus Training und Cardio

Je Art (Workouts als `strength`, Cardio nach Sportart) MUST aus Einheiten ab 10 Minuten eine Einheit mit `intensity` `moderate` entstehen; längere als 180 Minuten zählen mit 180. `perWeek` ist Anzahl durch 4, höchstens 21; `minutes` die kaufmännisch gerundete mittlere Dauer. Eine dem Rechner unbekannte Art entfällt mit `unknownKind:<Art>`, eine gekappte Häufigkeit meldet `perWeekCapped:<Art>`.

#### Scenario: Krafttraining

- **GIVEN** 8 beendete Workouts zu je 74 Minuten
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es `strength` mit `perWeek` 2, 74 Minuten und `moderate`

#### Scenario: Zu kurz und zu lang

- **GIVEN** je ein Workout mit 5 und mit 240 Minuten
- **WHEN** die Vorschläge berechnet werden
- **THEN** gibt es `strength` mit `perWeek` 0,25 und 180 Minuten

### Requirement: Herleitung der Aktivitätsvorschläge

Server und App MUST zu Stufe und Einheiten gleiche deutsche Herleitungstexte mit deutsch formatierten Zahlen liefern, bei gekappter Häufigkeit mit „Mehr als“. Ohne Stufe gibt es keinen Schritt-Text.

#### Scenario: Texte

- **GIVEN** 24 Tage mit Ø 8.214 Schritten und 8 Krafttrainings zu je 74 Minuten
- **WHEN** die Herleitung angezeigt wird
- **THEN** lautet sie „Ø 8.214 Schritte an 24 Tagen → Aktiv“ und „8 Krafttrainings in 4 Wochen, Ø 74 min“

### Requirement: Datengrundlage der Aktivitätsvorschläge

Quellen MUST die Schritte der Check-ins, beendete, nicht gelöschte Workouts und gespeicherte Cardio-Einheiten sein. Der Server liest nur Daten des angemeldeten Nutzers, mit dem Tag in der übergebenen Zeitzone. Die App liest ihren lokalen Speicher, ohne Netz, mit dem Tag in der Gerätezeitzone, und reicht die gespeicherte Sportart unverändert weiter.

#### Scenario: Zwei Konten

- **GIVEN** zwei Nutzer mit eigenen Check-ins und Trainings
- **WHEN** der Server die Vorschläge für einen liest
- **THEN** fließen nur dessen Daten ein

#### Scenario: Offline

- **GIVEN** lokale Check-ins, Workouts und Cardio-Einheiten ohne Netz
- **WHEN** die App die Vorschläge liest
- **THEN** berechnet sie diese aus dem lokalen Stand

### Requirement: Gespeicherte Herleitung berechneter Ziele

Backend und App MUST die Herleitung eines berechneten Ziels als reine Funktion identisch bauen (Fixture `energy-derivation-record.json`). Sie MUST die unveränderten Rechner-Ergebnisse als `formulaResults` und die übernommenen kcal und Gramm in `results` mit denselben Feldern enthalten, dazu `restDayProteinG` und `restDayFatG`. `results.formulaTdeeKcal` bleibt die Formelbasis. Sie MUST kompakt höchstens 8192 Byte groß sein.

#### Scenario: Ohne Anpassung

- **GIVEN** das Ergebnis des Genau-Modus mit Krafttraining beim Aufbau
- **WHEN** die Herleitung ohne Anpassung gebaut wird
- **THEN** nennen `formulaResults` und `results` je 2.730 und 3.138 kcal, `adjustedByUser` ist falsch und `userAdjustment` fehlt

#### Scenario: Größter Fall

- **GIVEN** 16 Einheiten, Körperfett und eine Anpassung beider Tage
- **WHEN** die Herleitung gebaut wird
- **THEN** bleibt sie unter der Hälfte des Limits einer Zielphase

### Requirement: Angepasste Ziele in der Herleitung

Geänderte Werte MUST auf zwei Nachkommastellen erhalten bleiben. Unverändertes Protein bleibt. Unverändertes Fett MUST an beiden Tagen nach „Makroziele des Bedarfsrechners“ dem übernommenen Ruhetag-Ziel folgen (Schnell-Modus: dem Ziel), unveränderte Kohlenhydrate je Tag dem kcal-Rest. Jeder Wert MUST über 0 und im Tageslimit liegen. Abweichungen vom Vorschlag MUST `adjustedByUser`, `userAdjustment` (`original`, `final`) und „angepasst“ in der Begründung (höchstens 500 Zeichen) ergeben.

#### Scenario: Nur kcal geändert

- **GIVEN** 80,47 kg, 3.138 und 2.730 kcal mit 161 g Protein und 76 g Fett
- **WHEN** der Nutzer 3.300 und 2.800 kcal übernimmt
- **THEN** bleibt das Protein, an beiden Tagen gelten `round(max(0,8·kg, 0,25·2.800/9))` = 78 g Fett, die Kohlenhydrate `floor((kcal − 4·Protein − 9·Fett) / 4)` sind 488 und 363 g
- **AND** die Begründung endet mit „angepasst: Trainingstag 3.300, Ruhetag 2.800 kcal“, weil Gramm, die nur den kcal folgen, nicht als geänderte Makros zählen

#### Scenario: Nur Trainingstag geändert

- **GIVEN** dieselben berechneten Ziele
- **WHEN** der Nutzer nur am Trainingstag 3.300 kcal übernimmt
- **THEN** bleibt mit dem Ruhetag-Ziel das Fett bei 76 g, und die Kohlenhydrate sind 493 und 350 g

#### Scenario: Ruhetag-Ziel außerhalb der Grenzen

- **WHEN** der Nutzer am Ruhetag 100.000 kcal einträgt
- **THEN** folgt daraus kein Fett, und `invalidInput` nennt nur `restDay.kcal`

#### Scenario: Makros ausdrücklich geändert

- **WHEN** der Nutzer am Ruhetag 90 g Fett und 300 g Kohlenhydrate einträgt
- **THEN** bleiben genau diese Werte erhalten

#### Scenario: Ungültige Werte

- **WHEN** ein Makro 0 g ist, ein Wert über dem Tageslimit liegt oder Protein und Fett keine Kohlenhydrate übrig lassen
- **THEN** gibt es keine Herleitung, sondern `invalidInput` mit den Feldern oder `macrosExceedEnergy`

#### Scenario: Voller Wert trotz Begrenzung

- **GIVEN** eine Begrenzung auf 2.988 und 2.580 kcal
- **WHEN** der Nutzer 3.138 und 2.730 kcal übernimmt
- **THEN** bleibt `recalculationLimit`, `userAdjustment.original` sind die begrenzten Ziele und die Begründung nennt Begrenzung und Anpassung ohne „Makros“

### Requirement: Zieltempo, Herkunft und Körperziel in der Herleitung

Sie MUST `rateTargetKgPerWeek` aus der berechneten Anpassung enthalten (`·7/5500` beim Zunehmen, `·7/7700` beim Abnehmen, 0 beim Halten), `inputOrigins` und den Snapshot des Körperziels (`id`, `kind`, Start- und Zielgewicht, Start- und Zieldatum). Gewicht: `checkIn` oder `manual`; Körperfett: `checkIn`, `suggested` oder `manual`; Alltagsstufe und PAL: `suggested`, `manual` oder `previousTarget`; Einheiten: `suggested` oder `manual`. Ungenutzte Werte haben keine Herkunft.

#### Scenario: Zieltempo beim Aufbau

- **GIVEN** eine berechnete Anpassung von +259 kcal
- **WHEN** die Herleitung auch mit geänderten kcal gebaut wird
- **THEN** ist `rateTargetKgPerWeek` 259·7/5500, etwa 0,33 kg je Woche

#### Scenario: Richtung passt nicht

- **GIVEN** ein Körperziel „Cut“ und ein Rechner-Ergebnis für Halten
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `bodyGoal`

#### Scenario: Körperfett aus der Waage

- **GIVEN** eine Rechnung mit Körperfett aus dem Check-in
- **WHEN** die Herleitung gebaut wird
- **THEN** hat Körperfett die Herkunft `checkIn` und die Herleitung ist gültig

#### Scenario: Vorheriges Ziel nur für Stufen

- **GIVEN** `previousTarget` als Herkunft von Gewicht, Körperfett und einer Einheit
- **WHEN** die Herleitung gebaut wird
- **THEN** gibt es `invalidInput` für `inputOrigins.weightKg`, `inputOrigins.bodyFatPercent` und `inputOrigins.sessions`

### Requirement: Einstiege des Bedarfsrechners

Die App MUST genau einen Bedarfsrechner haben, der am aktiven Körperziel rechnet. Unter Essen SHALL der Ziel-Editor nur die Zeile „Aus Körperziel neu berechnen“ zeigen, die denselben Rechner öffnet. Ohne aktives Körperziel MUST die Zeile deaktiviert sein und „Lege zuerst ein Körperziel an.“ erklären.

#### Scenario: Ohne Körperziel

- **GIVEN** kein aktives Körperziel
- **WHEN** der Nutzer den Ziel-Editor öffnet
- **THEN** ist „Aus Körperziel neu berechnen“ deaktiviert und erklärt „Lege zuerst ein Körperziel an.“

#### Scenario: Mit Körperziel

- **GIVEN** ein aktives Körperziel
- **WHEN** der Nutzer im Ziel-Editor „Aus Körperziel neu berechnen“ antippt
- **THEN** schließt der Editor und der Bedarfsrechner öffnet sich

### Requirement: Ablauf des Bedarfsrechners

Der Rechner MUST eine scrollbare Seite sein: Profil, Aktivität, Ziel, Ergebnis und Übernahme. Aktivität SHALL „Genau“ (Standard: Alltagsstufe und änderbare Einheiten, Herleitung als Fußnote) oder „Schnell“ (Aktivitätsstufe) sein. Die Richtung MUST aus dem Körperziel kommen; die Rate ist „Langsam“, „Moderat“ (Standard) oder „Schnell“, beim Halten keine. Das Ergebnis MUST live Verbrauch, Anpassung, Tagesziele, Makros, Warnungen, Vergleichsformeln und Quellen zeigen.

#### Scenario: Ergebnis im Genau-Modus

- **GIVEN** Mann, 22 Jahre, 180,9 cm, Check-in 80,47 kg, Körperziel Aufbau, überwiegend sitzend, 2 × 75 min Krafttraining moderat
- **WHEN** der Rechner mit Rate „Moderat“ rechnet
- **THEN** zeigt er Gesamtumsatz 2.587 kcal, Anpassung „+10 % · +259 kcal“, Ziel Ruhetag 2.730 kcal und Ziel Trainingstag 3.138 kcal

#### Scenario: Schnell-Modus

- **WHEN** der Nutzer „Schnell“ und eine Aktivitätsstufe wählt
- **THEN** zeigt das Ergebnis nur „Ziel“ ohne Ruhetag

### Requirement: Fehlende Angaben im Bedarfsrechner

Fehlen Profilangaben, MUST der Rechner statt eines Ergebnisses „Profil vervollständigen“ zeigen, das „Persönliche Daten“ öffnet. Fehlt ein Gewicht im Check-in, SHALL der Nutzer es im Rechner eintragen. Unter 18 Jahren MUST ein Hinweis statt eines Ergebnisses stehen. Ohne Schritte bleibt die Alltagsstufe ungewählt, ohne Trainings die Liste leer. Gewicht und Körperfett im Rechner MUST nur für die Rechnung gelten.

#### Scenario: Profil fehlt

- **GIVEN** Geburtsdatum, Größe oder Geschlecht fehlen
- **WHEN** der Rechner öffnet
- **THEN** gibt es kein Ergebnis und keine Übernahme, nur „Profil vervollständigen“
- **AND** nach dem Eintragen in „Persönliche Daten“ erscheint das Ergebnis

#### Scenario: Unter 18 Jahren

- **GIVEN** der Nutzer ist 16 Jahre alt
- **WHEN** alle anderen Angaben vorliegen
- **THEN** steht ein Hinweis auf das Mindestalter 18 statt eines Ergebnisses

### Requirement: Körperfett aus der Waage im Rechner

Im Rechner der App SHALL Körperfett aus dem neuesten Check-in der letzten 90 Tage (heute eingeschlossen) vorbelegt sein, wie in `preview_nutrition_targets`; sonst bleibt das Feld leer. Die Fußnote MUST den Check-in nennen. Eine geänderte oder geleerte Eingabe gilt.

#### Scenario: Körperfett aus der Waage vorbelegt

- **GIVEN** der Check-in vom 29.11. hat 80,47 kg und 18,5 % Körperfett
- **WHEN** der Rechner am 30.11. öffnet
- **THEN** steht 18,5 im Feld Körperfett und die Fußnote lautet „Gewicht und Körperfett aus dem Check-in vom 29.11.“

#### Scenario: Alter Waagenwert

- **GIVEN** der neueste Check-in mit Körperfett ist 90 Tage alt
- **WHEN** der Rechner öffnet
- **THEN** bleibt das Feld Körperfett leer

### Requirement: Berechnetes Ziel übernehmen

„Als Zielphase übernehmen“ MUST eine berechnete Zielphase ab heute speichern: Eingabe in Gramm, Salz und Ballaststoffe als Standard, Körperziel-ID und Herleitung in einem Schreibvorgang mit denselben Werten. Im Genau-Modus ist das Hauptziel der Trainingstag und `restDay` der Ruhetag, im Schnell-Modus gibt es kein `restDay`. Angepasste Werte MUST gespeichert und als `adjustedByUser` vermerkt werden. Danach schließt das Sheet mit einer Bestätigung.

#### Scenario: Übernahme im Genau-Modus

- **GIVEN** das Ergebnis 3.138 und 2.730 kcal
- **WHEN** der Nutzer übernimmt
- **THEN** gilt ab heute eine Zielphase mit Herkunft `Calculated`, 3.138 kcal und `restDay` 2.730 kcal
- **AND** die Bestätigung lautet „Kalorienziel ab heute: 3.138 / 2.730 kcal“

#### Scenario: Angepasste kcal

- **WHEN** der Nutzer vor der Übernahme 3.300 und 2.800 kcal einträgt
- **THEN** folgen Fett und Kohlenhydrate den neuen kcal, die Zielphase speichert 3.300 und 2.800 kcal, und die Herleitung hat `adjustedByUser`

#### Scenario: Ausdrücklich geänderte Makros

- **WHEN** der Nutzer am Ruhetag 90 g Fett und 300 g Kohlenhydrate einträgt
- **THEN** bleiben genau diese Werte erhalten; weichen kcal und Makro-Energie um mehr als 10 % ab, steht das unter den Werten

### Requirement: Herleitung berechneter Ziele anzeigen

Eine berechnete Zielphase MUST unter Essen „Berechnet · Körperziel …“ mit der Art des Körperziels und ihre Begründung zeigen. Antippen SHALL das Sheet „Herleitung“ öffnen, das die gespeicherte Herleitung nur lesend zeigt: zuerst die übernommenen Ziele, darunter Begrenzung (berechnet → begrenzt), Anpassung, reine Rechnung und Eingaben. Es MUST NOT mit aktuellen Profilwerten neu rechnen.

#### Scenario: Dieselben Zahlen wie beim Berechnen

- **GIVEN** eine übernommene Zielphase aus 3.138 und 2.730 kcal beim Aufbau
- **WHEN** der Nutzer „Berechnet · Körperziel Aufbau“ antippt
- **THEN** zeigt die Herleitung 3.138 und 2.730 kcal und Gesamtumsatz 2.587 kcal, auch nach einer Änderung des Profils

#### Scenario: Begrenzte Zielphase

- **GIVEN** eine auf 2.988 statt 3.138 kcal begrenzte Zielphase
- **WHEN** der Nutzer die Herleitung öffnet
- **THEN** zeigt sie die Begrenzung mit dem bisherigen Ziel und „Schrittweise begrenzt.“ unter den übernommenen Zielen

### Requirement: Gespeicherte Eingaben des Bedarfsrechners

Beim Öffnen MUST der Rechner Modus, Alltags- oder Aktivitätsstufe, Rate und Einheiten samt Herkunft aus der Herleitung der aktuellen berechneten Zielphase übernehmen, ohne zusätzlichen Speicher. Ohne berechnete Zielphase gelten die Aktivitätsvorschläge. Öffnet ihn der Hinweis zur Neuberechnung, gelten „Eigene Angaben bei der Neuberechnung“ und „Begrenzung der Neuberechnung“.

#### Scenario: Erneut öffnen

- **GIVEN** eine übernommene Zielphase mit „Überwiegend sitzend“ und 2 × 75 min Krafttraining
- **WHEN** der Nutzer den Rechner wieder öffnet
- **THEN** sind diese Eingaben gewählt und das Ergebnis ist wieder 3.138 und 2.730 kcal

### Requirement: Neuberechnung vorschlagen

Für die heute gültige Zielphase `Calculated` mit lesbarer Herleitung und aktivem Körperziel MUST die App beim Öffnen von Essen und Körper prüfen, ob eine Neuberechnung nahe liegt; manuelle Ziele nie. Genannt wird der erste Grund: Körperziel, Gewicht, Gesamtumsatz, Alltagsstufe, nächster Schritt einer Begrenzung, Rate verfehlt (nur online), Alter ab 28 Tagen. In den ersten 14 Tagen MUST nur ein geändertes Körperziel zählen. Bei „Rate verfehlt“ bietet Essen „Anpassen“ statt des Rechners.

#### Scenario: Manuelles Ziel

- **GIVEN** ein manuelles Ziel, 40 Tage alt, und ein anderes Körperziel
- **WHEN** der Nutzer Essen öffnet
- **THEN** gibt es keinen Hinweis

#### Scenario: Ruhezeit

- **GIVEN** eine berechnete Zielphase mit 80,47 kg und ein Check-in mit 76 kg
- **WHEN** die Zielphase 13 Tage alt ist
- **THEN** gibt es keinen Hinweis
- **AND** am 14. Tag lautet der Grund „Gewicht −4,5 kg seit der Berechnung.“

#### Scenario: Routine-Prüfung

- **GIVEN** unveränderte Daten
- **WHEN** die Zielphase 28 Tage alt ist
- **THEN** lautet der Grund „Letzte Berechnung vor 4 Wochen.“, mit 27 Tagen gibt es keinen Hinweis

#### Scenario: Rate verfehlt vor der Routine-Prüfung

- **GIVEN** eine 30 Tage alte Zielphase und zwei verfehlte Fenster
- **WHEN** der Nutzer Essen öffnet
- **THEN** nennt der Hinweis die Rate und bietet „Anpassen“ und „Ausblenden“

#### Scenario: Offline

- **GIVEN** zwei verfehlte Fenster und keine Verbindung
- **WHEN** der Nutzer Essen öffnet
- **THEN** erscheint kein Hinweis zur Rate und keine Fehlermeldung

### Requirement: Auslöser der Neuberechnung

Körperziel: andere Art, anderes Zielgewicht oder Zieldatum als im Snapshot; ID, Startwerte und Anzeigedaten zählen nicht. Gewicht: Ø der Check-ins von heute und den 6 Tagen davor (je Tag ein Wert) gegenüber der Berechnung, ab 2 kg oder 2,5 %; ohne Werte entfällt er. Gesamtumsatz: Neuberechnung mit aktuellem Profil und neuestem Check-in, ab 75 kcal oder 3 %. Alltagsstufe: eine vorgeschlagene weicht vom aktuellen Vorschlag ab. Vergleiche MUST in ganzen Hundertsteln gelten.

#### Scenario: Gewicht an der Grenze

- **GIVEN** 80,47 kg in der Herleitung
- **WHEN** das Ø-Gewicht 78,48 kg ist
- **THEN** gibt es keinen Hinweis, bei 78,47 kg (−2,00 kg) den Grund Gewicht

#### Scenario: Gesamtumsatz an der Grenze

- **GIVEN** 2.587 kcal Gesamtumsatz mit 2 × 75 min Krafttraining als Vorschlag
- **WHEN** der aktuelle Vorschlag 3 × pro Woche nennt (2.646 kcal, +59)
- **THEN** gibt es keinen Hinweis, bei 4 × (2.704 kcal, +117) den Grund Gesamtumsatz

#### Scenario: Körperziel unter gleicher ID geändert

- **GIVEN** dieselbe Körperziel-ID mit 87 statt 85 kg Zielgewicht
- **WHEN** die Zielphase einen Tag alt ist
- **THEN** lautet der Grund „Dein Körperziel hat sich geändert.“

#### Scenario: Gleiches Körperziel neu angelegt

- **GIVEN** ein neues Körperziel mit neuer ID, neuem Startgewicht und Startdatum, aber gleicher Art, gleichem Zielgewicht und Zieldatum
- **WHEN** die Zielphase fünf Tage alt ist
- **THEN** gibt es keinen Hinweis, und ein ausgeblendeter Hinweis bleibt ausgeblendet

### Requirement: Eigene Angaben bei der Neuberechnung

Die Neuberechnung MUST eigene Angaben (`manual`) beibehalten. Nur übernommene Vorschläge (`suggested`) SHALL den aktuellen Aktivitätsvorschlägen folgen: die Alltagsstufe dem vorgeschlagenen Wert, eine Einheit dem Vorschlag ihrer Art; andere Arten kommen nicht hinzu. Körperfett gilt wie im Rechner nur für eine Rechnung. Nach einer Übernahme aus dem Hinweis mit unveränderten Daten MUST bis zur Routine-Prüfung kein neuer Hinweis entstehen, außer dem nächsten Schritt einer Begrenzung.

#### Scenario: Eigene Alltagsstufe

- **GIVEN** eine gespeicherte eigene Alltagsstufe „Überwiegend sitzend“
- **WHEN** der aktuelle Vorschlag „Leicht aktiv“ ist
- **THEN** gibt es keinen Hinweis, und die Neuberechnung bleibt bei „Überwiegend sitzend“

#### Scenario: Eigene Einheit

- **GIVEN** eine eigene Einheit Krafttraining 2 × pro Woche
- **WHEN** der Vorschlag Krafttraining 4 × pro Woche nennt
- **THEN** bleibt die eigene Einheit, und der Gesamtumsatz ändert sich nicht

#### Scenario: Gelöschter Vorschlag

- **GIVEN** eine ohne die vorgeschlagene Krafteinheit übernommene Zielphase
- **WHEN** der Vorschlag weiter Krafttraining nennt
- **THEN** kommt die Einheit nicht zurück, und es gibt keinen Hinweis

### Requirement: Hinweis zur Neuberechnung anzeigen

Unter der Ziel-Karte unter Essen SHALL am heutigen Tag „Kalorienziel neu berechnen?“ mit dem Grund stehen, z. B. „Gewicht −2,3 kg seit der Berechnung.“; am Körperziel zeigt „Kalorienziel berechnen“ dieselbe Frage. Antippen MUST den Rechner als Neuberechnung öffnen. „Ausblenden“ MUST mit Bestätigung 14 Tage aufschieben, lokal je Konto und Zielphase ohne Sync; ein neues oder geändertes Körperziel hebt das auf.

#### Scenario: Ausblenden

- **GIVEN** ein Hinweis unter der Ziel-Karte
- **WHEN** der Nutzer „Ausblenden“ antippt
- **THEN** verschwindet er mit „Hinweis für 14 Tage ausgeblendet.“ und erscheint 14 Tage lang nicht, auch nach erneutem Öffnen

#### Scenario: Kontowechsel

- **GIVEN** ein auf diesem Gerät ausgeblendeter Hinweis
- **WHEN** ein anderes Konto dieselbe Prüfung hat
- **THEN** sieht es seinen Hinweis

#### Scenario: Neues Körperziel trotz Aufschub

- **GIVEN** ein ausgeblendeter Hinweis
- **WHEN** der Nutzer ein neues Körperziel anlegt
- **THEN** erscheint der Hinweis mit dem Grund Körperziel sofort

### Requirement: Begrenzung der Neuberechnung

Weicht im Rechner einer Neuberechnung das berechnete Hauptziel um mehr als 200 kcal vom bisherigen ab, MUST die Übernahme das bisherige Hauptziel ± 200 kcal vorschlagen und denselben Korrekturbetrag am Ruhetag anwenden; die Makros folgen den kcal. Sie erklärt „Große Sprünge schrittweise, nächste Prüfung in 2 Wochen.“ „Vollen Wert übernehmen“ SHALL die berechneten kcal eintragen. Die Begrenzung gilt für jede Rechnung in derselben Richtung des Körperziels.

#### Scenario: Deckel greift

- **GIVEN** ein bisheriges Hauptziel von 2.788 kcal
- **WHEN** die Neuberechnung 3.138 und 2.730 kcal ergibt (+350)
- **THEN** schlägt der Rechner 2.988 und 2.580 kcal vor, mit 72 g Fett an beiden Tagen

#### Scenario: Deckel greift nicht

- **GIVEN** ein bisheriges Hauptziel von 2.988 kcal
- **WHEN** die Neuberechnung 3.138 kcal ergibt (+150)
- **THEN** schlägt der Rechner 3.138 kcal vor

#### Scenario: Voller Wert

- **WHEN** der Nutzer bei einer Begrenzung „Vollen Wert übernehmen“ antippt
- **THEN** stehen 3.138 und 2.730 kcal in der Übernahme, und die Herleitung vermerkt Begrenzung und Anpassung

#### Scenario: Richtungswechsel

- **GIVEN** ein bisheriges Ziel aus „Aufbau“ mit 3.138 kcal
- **WHEN** das Körperziel jetzt „Abnehmen“ ist
- **THEN** begrenzt der Rechner nicht, und die Übernahme zeigt das volle Diät-Ziel

### Requirement: Begrenzung in der Herleitung

Backend und App MUST eine gegriffene Begrenzung als `recalculationLimit` mit `maxChangeKcal`, `previousKcal`, `correctionKcal`, `original` (berechnet) und `final` (begrenzt) speichern; sonst fehlt der Block. Die begrenzten Ziele sind dann der Vorschlag, die Begrenzung allein MUST NOT `adjustedByUser` setzen. Die Begründung nennt „begrenzt auf ±200 kcal, berechnet: …“. Ein bisheriges Ziel außerhalb der Grenzen ergibt `invalidInput` für `recalculationLimit.previousKcal`.

#### Scenario: Begrenzt ohne Anpassung

- **GIVEN** 3.138 und 2.730 kcal berechnet, bisher 2.788 kcal
- **WHEN** die Herleitung mit Begrenzung gebaut wird
- **THEN** nennt `results` 2.988 und 2.580 kcal, `formulaResults` bleibt, `correctionKcal` ist −150 und `adjustedByUser` ist falsch

#### Scenario: Genau 200 kcal

- **GIVEN** bisher 2.938 kcal
- **WHEN** die Herleitung 3.138 kcal ergibt
- **THEN** fehlt `recalculationLimit`; bei bisher 2.937,99 kcal greift sie mit 3.137,99 kcal

### Requirement: Eigenes Tempo

`customRatePercent` MUST eine ganze Zahl sein: beim Abnehmen 1 bis 40, beim Zunehmen 1 bis 15 (höchstens die Stufe `fast`); zusammen mit `rate` ist es ungültig. `fastRate` gilt auch für ein eigenes Tempo ab 20 % beim Abnehmen und 15 % beim Zunehmen. Die Begründung nennt „eigenes Tempo“.

#### Scenario: Aufbau über der Stufe schnell

- **WHEN** `customRatePercent` 16 beim Zunehmen berechnet wird
- **THEN** gibt es `invalidInput` für `customRatePercent`

### Requirement: Verlustgrenze für ein eigenes Tempo

Plant ein eigenes Tempo beim Abnehmen mehr als 1 % des Körpergewichts je Woche (|Anpassung| · 7 / 7700 > 0,01 · Gewicht), MUST der Rechner mit `rateAboveLimit` und dem höchsten ganzen Prozentwert ablehnen, der die Grenze einhält. Die festen Stufen MUST unverändert rechnen und behalten nur die Warnung `cutAboveOnePercentPerWeek`.

#### Scenario: Über der Grenze

- **GIVEN** 81,5 kg, 2.486 kcal Gesamtumsatz und `customRatePercent` 40 beim Abnehmen
- **WHEN** der Bedarf berechnet wird
- **THEN** gibt es `rateAboveLimit` für `customRatePercent` mit höchstens 36 % und kein Ergebnis

### Requirement: Zufuhr eines Ernährungstags

Der Server MUST die Zufuhr eines lokalen Tags für den beobachteten Gesamtumsatz genau einmal wählen: Tagebuch-Einträge haben Vorrang, die Kalorien des Check-ins gelten nur ohne Tagebuch-Einträge; beide werden nie addiert. Tage ohne Daten MUST als nicht beobachtet gelten, nicht als 0 kcal.

#### Scenario: Tagebuch und Check-in am selben Tag

- **GIVEN** ein Tag mit 2.000 kcal im Tagebuch und 3.000 kcal im Check-in
- **WHEN** die Zufuhr des Tages gewählt wird
- **THEN** zählen 2.000 kcal aus dem Tagebuch

### Requirement: Vollständige Ernährungstage

Der Server MUST einen Tag nach `nutrition-complete-day-v1` als vollständig werten: ein Tagebuch-Tag mit Einträgen in mindestens 2 verschiedenen Mahlzeiten und kcal ab 50 % des Tagesziels, ein Check-in-Tag mit kcal ab 50 % des Tagesziels. Das Tagesziel folgt dem Ziel eines Tages einschließlich Ruhetag-Ziel; ohne Zielversion gelten 1.200 kcal.

#### Scenario: Eine Mahlzeit

- **GIVEN** ein Tag mit 2.500 kcal, alle im Mittagessen, und ein Ziel von 2.400 kcal
- **WHEN** der Tag bewertet wird
- **THEN** ist er nicht vollständig

#### Scenario: Ruhetag-Ziel

- **GIVEN** eine Zielversion mit 3.000 kcal und Ruhetag-Ziel 2.000 kcal und ein als Ruhetag festgelegter Tag mit 1.100 kcal in zwei Mahlzeiten
- **WHEN** der Tag bewertet wird
- **THEN** ist er vollständig, weil 1.100 kcal mindestens 50 % von 2.000 kcal sind

### Requirement: Beobachteter Gesamtumsatz

Der Server MUST den Gesamtumsatz nach `tdee-observed-v1` aus 28 lokalen Tagen bis einschließlich `through` schätzen, ohne Angabe bis gestern; ein Tag nach heute MUST abgelehnt werden. Mit mindestens 14 vollständigen Tagen und 8 Wiegetagen gilt `observed = Ø kcal der vollständigen Tage − kgPerDay · Energiedichte`, `kgPerDay` aus dem OLS-Trend `weight-trend-ols-v1`, Energiedichte 5.500 kcal/kg bei Zunahme, sonst 7.700 kcal/kg. Fixture: `observed-tdee.json`.

#### Scenario: Zunahme

- **GIVEN** 26 vollständige Tage mit Ø 2.810 kcal, ein Trend von +0,31 kg pro Woche und ein Formelwert von 2.587 kcal
- **WHEN** der Umsatz geschätzt wird
- **THEN** ist die Energiedichte 5.500 kcal/kg, der beobachtete Wert etwa 2.566 kcal, die Gewichtung 0,69 und der gemischte Wert etwa 2.573 kcal

#### Scenario: Flacher Trend

- **GIVEN** ausreichende Daten mit exakt gleichem Gewicht
- **WHEN** der Umsatz geschätzt wird
- **THEN** ist die Energiedichte 7.700 kcal/kg und der beobachtete Wert gleich der durchschnittlichen Zufuhr

### Requirement: Mischung mit dem Formelwert

Der Server MUST mit `w = clamp((vollständigeTage − 14) / 14, 0, 1) · 0,8` zu `blended = formula · (1 − w) + observed · w` mischen, ohne Formelwert `blended = observed`. Formelwert ist `results.formulaTdeeKcal` der am Fensterende geltenden berechneten Zielphase; ein gemischter Wert MUST NOT als Formel dienen. Ohne berechnete Phase rechnet der Server `kcal-calc-v1` aus persönlichen Daten, neuestem Gewicht und Aktivitätsvorschlägen; fehlt etwas, ist der Formelwert leer.

#### Scenario: Gemischtes Ziel übernommen

- **GIVEN** eine berechnete Zielphase, deren `tdeeKcal` bereits gemischt ist und deren `formulaTdeeKcal` 2.587 kcal beträgt
- **WHEN** der Umsatz erneut geschätzt wird
- **THEN** ist der Formelwert 2.587 kcal, nicht der gemischte Wert

### Requirement: Fehlende oder ungültige Schätzung

Unter den Mindestdaten oder bei einem beobachteten Wert ≤ 0 MUST `observedTdeeKcal` und `blendedTdeeKcal` leer sein, mit den Gründen `notEnoughCompleteDays`, `notEnoughWeighIns` oder `invalidObservedEstimate`; der Formelwert bleibt verfügbar. Gerundet wird erst bei der Ausgabe.

#### Scenario: Zu wenige Tage

- **GIVEN** 13 vollständige Tage oder 7 Wiegetage im Fenster
- **WHEN** der Umsatz geschätzt wird
- **THEN** sind beobachteter und gemischter Wert leer, mit `notEnoughCompleteDays` bzw. `notEnoughWeighIns`
- **AND** der Formelwert bleibt verfügbar

### Requirement: Gesamtumsatz der Vorwoche und Zugriff

Das 7 Tage früher endende Fenster MUST unabhängig gleich berechnet und als `previousWeek` geliefert werden. `GET /api/v1/insights/energy-expenditure` und das MCP-Tool `get_energy_expenditure` MUST dasselbe Ergebnis liefern und nur Daten des angemeldeten Nutzers verwenden.

#### Scenario: Zwei Nutzer

- **GIVEN** Nutzer A und B mit eigenen Ernährungstagen und Check-ins
- **WHEN** Nutzer A den Endpunkt oder `get_energy_expenditure` aufruft
- **THEN** fließen nur die Daten von A ein

### Requirement: Beobachteter Gesamtumsatz im Bedarfsrechner

Backend und App MUST `kcal-calc-v1` optional mit einem beobachteten Wert identisch mischen (Fixture `energy-calculator.json`): `effektiv = Formel · (1 − Gewicht) + beobachtet · Gewicht`, Ruhetag-Umsatz um denselben Betrag verschoben, Anpassung, Ziele und Makros vom effektiven Wert. `formulaResults` MUST rein bleiben, `tdeeSource` ist `blended`, `observed` nennt Fenster, Wert, Gewicht, Formel- und Mischwert. Die App mischt nur online mit den aktuellen Eingaben.

#### Scenario: Mischung mit Ruhetag

- **GIVEN** Formel 2.600 kcal mit Ruhetag-Umsatz 2.400 und typischer Einheit 700 kcal, Aufbau +10 %
- **WHEN** mit beobachteten 2.400 kcal und Gewicht 0,5 gerechnet wird
- **THEN** ist der Gesamtumsatz 2.500 kcal, das Ruhetag-Ziel 2.550 und das Trainingstag-Ziel 3.250 kcal, die Differenz bleibt 700

#### Scenario: Fall 4 gemischt

- **GIVEN** Fall 4 des Rechners (Formel 2.587 kcal)
- **WHEN** mit 2.566 kcal und Gewicht 0,69 gerechnet wird
- **THEN** nennen `results` 2.573 kcal, 2.713 und 3.121 kcal, `formulaResults` weiter 2.587, 2.730 und 3.138 kcal

#### Scenario: Offline

- **GIVEN** keine Verbindung
- **WHEN** der Nutzer den Rechner öffnet
- **THEN** rechnet er mit der reinen Formel, ohne Fehlermeldung

### Requirement: Formel-Makros neben der Mischung

Mit beobachtetem Wert MUST nur die effektive Rechnung `macrosExceedEnergy` auslösen (Fixture `energy-calculator.json`). Lässt die reine Formel nach Eiweiß und Fett keine Kohlenhydrate übrig, MUST `formulaResults` dort 0 g nennen; Gesamtumsatz, Kalorienziele, Eiweiß und Fett der Formel bleiben unverändert.

#### Scenario: Formel ohne Kohlenhydrate

- **GIVEN** eine Formel mit Ruhetag-Ziel 1.838 kcal, 286 g Eiweiß und 104 g Fett
- **WHEN** mit beobachteten 3.600 kcal und Gewicht 0,7 gerechnet wird
- **THEN** nennen `results` 2.355 und 3.062 kcal mit 68 und 245 g Kohlenhydraten, `formulaResults` 1.838 und 2.545 kcal mit 0 und 116 g, ohne Fehler

#### Scenario: Gemischter Wert ohne Kohlenhydrate

- **GIVEN** dieselbe Person
- **WHEN** mit beobachteten 2.000 kcal und Gewicht 0,7 gerechnet wird (Ruhetag 1.459 kcal)
- **THEN** scheitert die Rechnung mit `macrosExceedEnergy`

### Requirement: Beobachteten Gesamtumsatz anzeigen

Die App MUST die Schätzung nur online laden, je Tag im Speicher halten und bei Fehlern still ausblenden. Die Ergebnis-Karte des Rechners MUST „Beobachtet“ mit Wert und „28 Tage, 26 vollständig, 24 Wiegungen“ zeigen, ohne Wert den Grund (z. B. „Noch zu wenige vollständige Tage (11 von 14)“); mit Mischung „Gesamtumsatz“ (gemischt) und darunter „Formel“. Am Körperziel SHALL „Verbrauch (beobachtet)“ auf 10 kcal gerundet stehen. Textgröße 2 MUST ohne Überlauf bleiben.

#### Scenario: Körperziel

- **GIVEN** ein beobachteter Wert von 2.566 kcal
- **WHEN** der Nutzer Körper öffnet
- **THEN** steht am Körperziel „Verbrauch (beobachtet)“ mit 2.570 kcal

#### Scenario: Zu wenige Tage

- **GIVEN** 11 vollständige Tage
- **WHEN** der Rechner rechnet
- **THEN** zeigt „Beobachtet“ den Grund „Noch zu wenige vollständige Tage (11 von 14)“, und gerechnet wird mit der Formel

### Requirement: Auslöser Rate verfehlt

Die App MUST für eine berechnete Zielphase prüfen, ob der Gewichtstrend das Zieltempo verfehlt: erwartet `rateTargetKgPerWeek` (Halten 0), Dichte 5.500 beim Aufbau, sonst 7.700; verfehlt heißt `|trend − erwartet| > max(0,5 · |erwartet|, 0,0025 · Gewicht)`, strikt und in ganzen Zehntausendsteln. Aktuelles Fenster und `previousWeek` MUST beide einen beobachteten Wert haben und verfehlen. Vorschlag `round10((erwartet − trend) · Dichte / 7)`, gedeckelt auf ±200 kcal, halbe Schritte weg von null.

#### Scenario: Aufbau zu langsam

- **GIVEN** eine Anpassung von +259 kcal (erwartet 0,33 kg/Woche), Trend 0,12 und Vorwoche 0,10
- **WHEN** die App prüft
- **THEN** lautet der Hinweis „Gewicht steigt langsamer als geplant (+0,12 statt +0,33 kg/Woche). Ziel um +160 kcal anheben?“

#### Scenario: Halten

- **GIVEN** Halten bei 80 kg, Trend +0,21 und Vorwoche +0,22 kg/Woche
- **WHEN** die App prüft
- **THEN** schlägt sie −200 kcal vor (−230 gedeckelt); bei genau +0,20 gibt es keinen Hinweis

#### Scenario: Nur ein Fenster verfehlt

- **GIVEN** das aktuelle Fenster verfehlt, die Vorwoche trifft das Band oder hat keinen beobachteten Wert
- **WHEN** die App prüft
- **THEN** gibt es keinen Hinweis

### Requirement: Anpassung nach dem Verlauf

„Anpassen“ MUST eine Zielphase `Calculated` ab heute anlegen: beide Tagesziele = beim Berechnen übernommene Ziele + Summe aller Schritte, Eiweiß wie berechnet, Fett und Kohlenhydrate wie im Rechner. Formelbasis, `adjustmentKcal`, Zieltempo und `userAdjustment` MUST bleiben. `observedAdjustments` hält höchstens vier Schritte (Datum, Delta, Trend, erwartet), ältere fasst `earlierObservedAdjustments` zusammen. Die Begründung endet mit „· angepasst nach Verlauf +160“.

#### Scenario: Erste Anpassung

- **GIVEN** Fall 4 mit 3.138 und 2.730 kcal
- **WHEN** der Nutzer +160 anpasst
- **THEN** gelten 3.298 und 2.890 kcal, `formulaResults` und `adjustmentKcal` 259 bleiben

#### Scenario: Fünfte Anpassung

- **GIVEN** vier gespeicherte Schritte
- **WHEN** ein fünfter dazukommt
- **THEN** stehen die letzten vier einzeln, der älteste nur in `earlierObservedAdjustments`, und die Herleitung bleibt unter 8192 Byte

### Requirement: Tagesart in der Reihenfolge

Im Rhythmus-Modus Reihenfolge plant der Rhythmus keinen Tag. Die automatische Tagesart MUST deshalb nur dann Trainingstag sein, wenn an dem Tag ein nicht gelöschtes Krafttraining gestartet und beendet wurde; ein laufendes Training zählt nicht. Eine vom Nutzer festgelegte Tagesart MUST Vorrang behalten. App, API und Assistent MUST dieselbe Tagesart und dasselbe Ziel einschließlich Aktivitätsausgleich liefern.

#### Scenario: Tag ohne Training
- **GIVEN** die Reihenfolge A, B, C mit B als Nächstes und ein Ziel mit Ruhetag-Ziel
- **WHEN** die App die Tagesart eines Tages ohne beendetes Krafttraining bestimmt
- **THEN** ist der Tag ein Ruhetag mit dem Ruhetag-Ziel

#### Scenario: Tag mit Training
- **GIVEN** die Reihenfolge A, B, C
- **WHEN** der Nutzer heute ein Training aus B beendet
- **THEN** ist heute ein Trainingstag

#### Scenario: Festgelegter Trainingstag
- **GIVEN** die Reihenfolge A, B, C und der Nutzer hat heute als Trainingstag festgelegt, aber noch nicht trainiert
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** gilt das Trainingstag-Ziel

#### Scenario: Gleicher Ausgleich in App und Assistent
- **GIVEN** Ausgleich an und ein Fall aus `activity-adjustment.json`
- **WHEN** App und `get_nutrition_days` das Ziel dieses Tages bestimmen
- **THEN** liefern beide dasselbe Ziel und denselben Ausgleich

### Requirement: Gemeinsame Netto-Regel für Einheiten

Die Energie je Trainingseinheit (`training-session` „Energie je Einheit“) MUST dieselbe Netto-Regel wie „Netto-Energie des Sports“ nutzen: Stunden · max(0, Brutto je Stunde − Grundumsatz/24), Grundumsatz nach Mifflin 1990 und die MET-Tabelle dieses Bedarfsrechners. Die Energie einzelner Einheiten MUST NOT in Kalorienziele, Tagesarten oder die Herleitung einfließen; der Aktivitätsausgleich nutzt nur die Tagessumme aus Apple Health.

#### Scenario: Krafttraining wie im Bedarfsrechner
- **GIVEN** ein Mann, 35 Jahre, 180 cm, 80 kg und 58 Minuten Kraft (3,5 MET)
- **WHEN** die Einheit geschätzt wird
- **THEN** ist die Energie 58/60 · max(0, 3,5·80 − 1755/24) = 200 kcal

#### Scenario: Ziele bleiben
- **GIVEN** ein Tag mit einer Einheit von 200 kcal
- **WHEN** der Nutzer seine Kalorienziele ansieht
- **THEN** sind sie unverändert

### Requirement: Aktivitätsausgleich activity-adjustment-v1

Ist `activityAdjustment` der an Tag D gültigen Version an, MUST das Tagesziel einen Ausgleich nach `activity-adjustment-v1` erhalten: X = D − 1, A(X) die aktive Energie von X aus Apple Health, μ der ungerundete Mittelwert des Verlaufs. Ausgleich = 0,75 · (A(X) − μ), auf ganze kcal halb von 0 weg gerundet, dann auf −250 bis +1.000 kcal begrenzt (`limited`). Ohne A(X) gilt 0 mit Status `noData`, aus gilt `off`. App und Server MUST gleich rechnen (Fixture `activity-adjustment.json`).

#### Scenario: Mehr bewegt
- **GIVEN** Ausgleich an, Ruhetag-Ziel 2.730 kcal mit 350 g Kohlenhydraten, gestern ein Ruhetag mit 1.150 kcal aktiver Energie und an 12 Ruhetagen der 28 Tage davor im Mittel 630 kcal
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** ist der Ausgleich +390 kcal, das Ziel 3.120 kcal und die Kohlenhydrate 447 g, auch wenn heute Aktivität dazukommt

#### Scenario: Weniger bewegt
- **GIVEN** dieselben Ziele und derselbe Verlauf, gestern 450 kcal
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** ist der Ausgleich −135 kcal, das Ziel 2.595 kcal und die Kohlenhydrate 316 g

#### Scenario: Halbe kcal
- **GIVEN** derselbe Verlauf, gestern 900 kcal
- **WHEN** der Ausgleich berechnet wird
- **THEN** ergibt 0,75 · 270 = 202,5 den Ausgleich +203 kcal und das Ziel 2.933 kcal mit 400 g Kohlenhydraten

#### Scenario: Begrenzt nach unten und oben
- **GIVEN** derselbe Verlauf
- **WHEN** gestern 120 kcal bzw. 2.400 kcal erfasst sind
- **THEN** ist der Ausgleich −250 kcal (statt −383) mit Ziel 2.480 kcal und 287 g bzw. +1.000 kcal (statt +1.328) mit Ziel 3.730 kcal und 600 g, jeweils mit `limited`

#### Scenario: Gestern ohne Daten
- **GIVEN** Ausgleich an und für gestern keine aktive Energie
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** ist der Status `noData`, der Ausgleich 0 und das Ziel das der Tagesart

#### Scenario: Gestern mit 0 kcal
- **GIVEN** Ausgleich an, für gestern der Wert 0 kcal und ein Mittel von 630 kcal
- **WHEN** der Ausgleich berechnet wird
- **THEN** ist er −250 kcal mit `limited`

#### Scenario: Ausgeschaltet
- **GIVEN** die gültige Version hat den Ausgleich aus oder kennt das Feld nicht
- **WHEN** die App das Ziel bestimmt
- **THEN** ist der Status `off`, und das Ziel ist das der Tagesart wie bisher

### Requirement: Verlauf des Aktivitätsausgleichs

Der Verlauf MUST alle Tage d von X − 28 bis X − 1 mit aktiver Energie (auch 0) enthalten, deren wirksame Tagesart k(d) der von X gleicht; k(d) ist die Tagesart, die das Ziel eines Tages für d wählt, und null bei einer Version ohne Ruhetag-Ziel. Ist k(X) null, zählen alle Tage mit Daten. Mit weniger als 7 Tagen MUST der Ausgleich 0 mit Status `insufficientHistory` und der Anzahl sein. Der Ausgleich MUST NOT gespeichert werden; er wird immer neu berechnet.

#### Scenario: Zu wenig Verlauf
- **GIVEN** Ausgleich an, gestern ein Ruhetag mit Daten und nur 6 Ruhetage mit Daten in den 28 Tagen davor
- **WHEN** die App das Ziel von heute bestimmt
- **THEN** ist der Status `insufficientHistory` mit 6 Tagen, der Ausgleich 0 und das Ziel das der Tagesart

#### Scenario: Trainingstag gestern, Ruhetag heute
- **GIVEN** gestern ein Trainingstag, heute ein Ruhetag
- **WHEN** der Ausgleich berechnet wird
- **THEN** bilden die Trainingstage mit Daten die Basis, und der Ausgleich kommt zum Ruhetag-Ziel

#### Scenario: Version ohne Ruhetag-Ziel
- **GIVEN** die an gestern gültige Version hat kein Ruhetag-Ziel
- **WHEN** der Ausgleich berechnet wird
- **THEN** bilden alle Tage mit Daten eine Gruppe

#### Scenario: Tagesart nachträglich geändert
- **GIVEN** der Ausgleich von heute nutzt gestern als Ruhetag
- **WHEN** der Nutzer gestern als Trainingstag festlegt
- **THEN** bilden ab dem nächsten Anzeigen die Trainingstage die Basis

#### Scenario: Spätere Korrektur aus Apple Health
- **GIVEN** Apple Health korrigiert die aktive Energie von gestern
- **WHEN** die App den neuen Wert importiert
- **THEN** ändert sich das Ziel von heute mit, und die Herleitung zeigt den neuen Wert

#### Scenario: Im Mittel null
- **GIVEN** 28 Tage einer Tagesart mit einem gleich bleibenden Verlauf, dessen Abweichungen symmetrisch um das Mittel liegen, ohne Begrenzung
- **WHEN** die Ausgleiche dieser Tage summiert werden
- **THEN** ist die Summe 0 bis auf Rundung

### Requirement: Makros mit Aktivitätsausgleich

Mit Ausgleich MUST das Kohlenhydratziel um `floor(Ausgleich / 4)` g steigen oder sinken (abgerundet zu −∞), damit die Makro-kcal nie über dem Ziel liegen; Protein und Fett MUST gleich bleiben. Ziel und Kohlenhydrate MUST NOT unter 0 fallen.

#### Scenario: Negativer Ausgleich
- **GIVEN** ein Ausgleich von −135 kcal und 350 g Kohlenhydrate
- **WHEN** das Tagesziel berechnet wird
- **THEN** sind die Kohlenhydrate 316 g (floor(−33,75) = −34), Protein und Fett unverändert

### Requirement: Aktivitätsausgleich einstellen

Der Ziel-Editor SHALL unter den kcal-Feldern den Schalter „Aktivitätsausgleich“ zeigen, standardmäßig aus, mit dem Fußtext „Hast du dich gestern mehr oder weniger bewegt als üblich, ändert sich dein Ziel heute um 75 % des Unterschieds (Apple Health). Gilt ab heute.“ Ändern gilt wie andere Zieländerungen ab heute. Ohne Health-Freigabe MUST das Einschalten deaktiviert sein, mit Grund und Weg zur Freigabe; Ausschalten bleibt möglich.

#### Scenario: Einschalten gilt ab heute
- **GIVEN** der Ausgleich ist aus, gestern hatte 1.150 kcal aktive Energie
- **WHEN** der Nutzer ihn heute einschaltet und speichert
- **THEN** hat heute den Ausgleich mit gestern als Bezug, und gestern behält sein Ziel ohne Ausgleich in Tageskarte, Durchschnitt, Wochenrückschau und MCP

#### Scenario: Ohne Health-Freigabe
- **GIVEN** auf dem Gerät wurde die Apple-Health-Freigabe noch nicht angefragt, und der Ausgleich ist aus
- **WHEN** der Nutzer den Ziel-Editor öffnet
- **THEN** ist der Schalter deaktiviert, darunter stehen der Grund und die Aktion zur Freigabe

#### Scenario: Neue Ziele behalten die Einstellung
- **GIVEN** der Ausgleich ist an
- **WHEN** der Nutzer im Ziel-Editor die kcal ändert oder ein berechnetes Ziel übernimmt
- **THEN** bleibt der Ausgleich der neuen Version an

### Requirement: Umschalten setzt eine berechnete Zielphase fort

Eine berechnete Version, die gegenüber der berechneten Version am Vortag mit derselben Herleitung nur den Aktivitätsausgleich umschaltet, MUST deren Zielphase fortsetzen: Der Hinweis zur Neuberechnung zählt das Alter ab dem ersten Tag dieser Zielphase, in App und Server gleich (`contracts/fixtures/calculated-since.json`), und „Ausblenden“ gilt für die ganze Zielphase. Gleiche Herleitung mit gleichem Schalter ist eine Neuberechnung und beginnt eine neue Zielphase.

#### Scenario: Umschalten zählt das Alter weiter
- **GIVEN** ein berechnetes Ziel ohne Ausgleich gilt seit 01.10.
- **WHEN** der Nutzer am 20.11. im Ziel-Editor nur den Ausgleich einschaltet und speichert
- **THEN** gilt ab 20.11. eine berechnete Version mit derselben Herleitung, und der Hinweis zur Neuberechnung zählt ab 01.10., z. B. „Letzte Berechnung vor 7 Wochen.“

#### Scenario: Ausblenden gilt nach dem Umschalten weiter
- **GIVEN** der Nutzer hat den Hinweis zur Neuberechnung eines berechneten Ziels ausgeblendet
- **WHEN** er vor Ablauf der 14 Tage nur den Ausgleich umschaltet
- **THEN** bleibt der Hinweis ausgeblendet

#### Scenario: Neuberechnung mit gleichem Ergebnis
- **GIVEN** ein berechnetes Ziel mit Ausgleich gilt seit 01.10.
- **WHEN** der Nutzer am 20.11. neu berechnet und dieselbe Herleitung übernimmt
- **THEN** beginnt die Zielphase am 20.11., und der Hinweis zählt ab dort

### Requirement: Aktivitätsausgleich in der Tageskarte

Ist der Ausgleich an, SHALL die Tageskarte im Tab „Essen“ den Kalorienbalken mit dem Ziel einschließlich Ausgleich und darunter eine Zeile „Aktivitätsausgleich“ mit Wert und Grund zeigen; die Texte je Status nennen die Szenarien. Plus ist grün, Minus neutral; das Vorzeichen steht immer im Text, und kein Zustand MUST nur über Farbe erkennbar sein.

#### Scenario: Zeile mit Plus
- **GIVEN** der Ausgleich von heute ist +390 kcal bei 520 kcal Abweichung
- **WHEN** der Nutzer den Tab „Essen“ öffnet
- **THEN** zeigt die Tageskarte 3.120 kcal als Ziel und die Zeile „Aktivitätsausgleich“ mit „+390 kcal“ in Grün und „gestern 520 kcal mehr bewegt als üblich“

#### Scenario: Zeile mit Minus
- **GIVEN** der Ausgleich von heute ist −135 kcal bei 180 kcal Abweichung
- **WHEN** der Nutzer den Tab „Essen“ öffnet
- **THEN** zeigt die Zeile „−135 kcal“ ohne Warnfarbe und „gestern 180 kcal weniger bewegt als üblich“

#### Scenario: Begrenzt nach unten
- **GIVEN** der Ausgleich wurde auf −250 kcal begrenzt
- **WHEN** die Tageskarte erscheint
- **THEN** zeigt die Zeile „−250 kcal“, „begrenzt“ und „Uhr gestern nicht getragen?“; bei +1.000 kcal steht nur „begrenzt“

#### Scenario: Zu wenig Verlauf in der Tageskarte
- **GIVEN** der Status ist `insufficientHistory` mit 4 Ruhetagen
- **WHEN** die Tageskarte erscheint
- **THEN** zeigt die Zeile „ab 7 Ruhetagen mit Daten (bisher 4)“ ohne Wert, und das Ziel ist das der Tagesart

#### Scenario: Wie üblich bewegt
- **GIVEN** der Ausgleich von heute ist 0 kcal mit Status `applied`
- **WHEN** die Tageskarte erscheint
- **THEN** zeigt die Zeile „0 kcal“ und „gestern wie üblich bewegt“

#### Scenario: Gestern ohne Daten in der Tageskarte
- **GIVEN** der Status ist `noData`
- **WHEN** die Tageskarte erscheint
- **THEN** zeigt die Zeile „gestern keine Aktivitätsdaten“ ohne Wert

#### Scenario: Ausgeschaltet keine Zeile
- **GIVEN** der Ausgleich ist aus
- **WHEN** die Tageskarte erscheint
- **THEN** gibt es keine Zeile „Aktivitätsausgleich“

#### Scenario: VoiceOver und große Schrift
- **GIVEN** der Ausgleich ist +390 kcal bei 520 kcal Abweichung und die Textgröße ist 2
- **WHEN** VoiceOver die Zeile vorliest und die Karte erscheint
- **THEN** liest es „Aktivitätsausgleich, plus 390 Kilokalorien, gestern 520 Kilokalorien mehr bewegt als üblich“, Titel und Wert stehen gestapelt, und nichts läuft über

### Requirement: Herleitung des Aktivitätsausgleichs

Ein Tipp auf die Zeile SHALL das Sheet „Aktivitätsausgleich“ öffnen: Basis (Ziel der Tagesart), Gestern (aktive Energie, Mittel der Tagesart mit „Ø aus N Tagen“, Abweichung), Anrechnung (75 % mit Ausgleich und Grenze, Tagesziel, Kohlenhydrate), am heutigen Tag die Vorschau „Heute bisher N kcal · zählt morgen“, den Fußtext zur Begründung und „In den Zielen einstellen“.

#### Scenario: Herleitung ansehen
- **GIVEN** der Ausgleich von heute ist +390 kcal und heute wurden bisher 410 kcal aktive Energie importiert
- **WHEN** der Nutzer auf die Zeile tippt
- **THEN** zeigt das Sheet Ziel Ruhetag 2.730 kcal, gestern 1.150 kcal, Mittel 630 kcal (Ø aus 12 Tagen), Abweichung +520 kcal, 75 % mit +390 kcal, Tagesziel 3.120 kcal, Kohlenhydrate 447 g, „Heute bisher 410 kcal · zählt morgen“ und „In den Zielen einstellen“

### Requirement: Umsatz ohne Aktivitätsausgleich

Vollständige Ernährungstage (`nutrition-complete-day-v1`), der beobachtete Gesamtumsatz `tdee-observed-v1`, der Bedarfsrechner und „Auslöser Rate verfehlt“ MUST das Ziel ohne Aktivitätsausgleich verwenden; aktive Energie MUST NOT in Rechner-Vorschläge einfließen.

#### Scenario: Beobachteter Umsatz bleibt gleich
- **GIVEN** derselbe Verlauf mit Zufuhr und Gewicht, einmal mit Ausgleich an und einmal aus
- **WHEN** der Server `tdee-observed-v1` berechnet
- **THEN** sind vollständige Tage, beobachteter und gemischter Umsatz in beiden Fällen gleich

### Requirement: Aktivitätsausgleich synchronisieren

Jede Zielversion MUST `activityAdjustment` als optionales Feld synchronisieren. Fehlt es in einer Mutation, MUST eine neue Version „aus“ und eine gespeicherte ihren Wert behalten, damit eine ältere App den Schalter nicht überschreibt. Ältere Apps SHALL den Plan weiter lesen und schreiben können.

#### Scenario: Ältere App ändert Ziele
- **GIVEN** die Version von heute hat den Ausgleich an, und eine ältere App ohne das Feld sendet geänderte kcal für dieselbe Version
- **WHEN** der Server die Mutation anwendet
- **THEN** speichert er die kcal, der Ausgleich bleibt an, und es gibt keinen Konflikt

#### Scenario: Neue Version ohne Feld
- **WHEN** eine Mutation eine neue Version ohne `activityAdjustment` anlegt
- **THEN** speichert der Server sie mit Ausgleich aus

#### Scenario: Offline umschalten
- **GIVEN** das Gerät ist offline
- **WHEN** der Nutzer den Ausgleich einschaltet
- **THEN** zeigt die App sofort das Ziel mit Ausgleich, und nach Wiederverbindung hat der Server die Version mit `activityAdjustment` an, genau einmal
