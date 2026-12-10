## ADDED Requirements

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

## MODIFIED Requirements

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
