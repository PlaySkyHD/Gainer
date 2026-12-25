# week-review Specification

## Purpose

Die Wochenrückschau fasst eine abgeschlossene Woche (Montag bis Sonntag, lokal) über Training, Ernährung, Gewicht, Cardio, Schritte und Wasser zusammen, vergleicht sie mit der Vorwoche und zeigt Lücken als fehlend.

## Requirements

### Requirement: Kennzahlen der Woche

Das System SHALL für eine Woche von Montag bis Sonntag (lokale Kalendertage) nach `week-review-v2` je Bereich Kennzahlen rechnen: Training, Ernährung, Gewicht, Cardio, Schritte und Wasser. Ein Bereich ohne Daten in der Woche MUST `null` sein, nie 0. Durchschnitte MUST nur über Tage mit Wert laufen und ganzzahlig kaufmännisch gerundet sein, Gewicht auf 0,1 in der Kontoeinheit. Die Berechnung MUST ohne Sprachmodell erfolgen.

#### Scenario: Fehlende Ernährungstage
- **GIVEN** in der Woche fünf Tage mit Ernährungseinträgen mit 2.000, 2.100, 2.200, 1.900 und 2.300 kcal
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist die Ernährung „5 von 7 Tagen erfasst“ mit Ø 2.100 kcal

#### Scenario: Bereich ohne Daten
- **GIVEN** eine Woche ohne Cardio-Einheit
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist der Bereich Cardio `null` und das Sheet zeigt dort „Keine Daten“

### Requirement: Training der Woche

Training MUST Trainingstage (Tage mit mindestens einem beendeten Krafttraining), das am Ende der Woche gültige Wochenziel, Trainings, Sätze und Volumen ohne Aufwärmsätze wie der Verlauf liefern. Die Volumen-Änderung MUST (Woche − Vorwoche) / Vorwoche × 100 auf ganze % kaufmännisch sein, ohne Vorwochenvolumen keine. Neue Rekorde MUST Rekordereignisse der Woche mit früherem Wert derselben Art sein, je Übung und Art der höchste, nach Übungsname sortiert.

#### Scenario: Erste Ausführung ist kein Rekord
- **GIVEN** eine Übung, die in dieser Woche zum ersten Mal trainiert wird
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** zählt sie nicht als neuer Rekord

#### Scenario: Gleichstand ist kein Rekord
- **GIVEN** in dieser Woche dasselbe Höchstgewicht wie der bisherige Bestwert
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** entsteht kein neuer Rekord für das Höchstgewicht

#### Scenario: Vorwoche ohne Volumen
- **GIVEN** die Vorwoche ohne Training
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** hat das Training keine Volumen-Änderung

### Requirement: Ernährung der Woche

Ernährung MUST erfasste Tage von 7, Ø kcal, Ø Protein und die Tage mit getroffenem Kalorien- und Proteinziel liefern, jeweils von den erfassten Tagen mit Ziel. Das Tagesziel MUST wie beim Ernährungsdurchschnitt aus der gültigen Version, der Tagesart und dem Aktivitätsausgleich folgen, für Protein aus Version und Tagesart. Kalorien gelten bei |kcal − Ziel| ≤ 10 % als getroffen, Protein ab 90 % des Ziels, beide Grenzen inklusive.

#### Scenario: Grenzen
- **GIVEN** das Tagesziel 2.000 kcal und 150 g Protein, ein Tag mit 2.200 kcal und 135 g, ein Tag mit 1.800 kcal und 134,85 g
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist das Kalorienziel an 2 von 2 Tagen und das Proteinziel an 1 von 2 Tagen getroffen

#### Scenario: Ausgleich in der Woche
- **GIVEN** Ziel 2.000 kcal und 150 g Protein, Ausgleich an mit −200 kcal an einem Tag mit 1.750 kcal und 150 g
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** gilt an diesem Tag 1.800 kcal als Ziel, das Kalorienziel ist getroffen, und das Proteinziel bleibt 150 g

### Requirement: Gewicht, Cardio, Schritte und Wasser der Woche

Gewicht MUST Ø Gewicht, Änderung zur Vorwoche (nur wenn beide Wochen Gewicht haben), Tage mit Gewicht und am Sonntag den Ziel-Fortschritt nach `body-goal-progress-v1` liefern, nur mit an diesem Tag aktivem Ziel. Cardio MUST Einheiten, Dauer und Minuten im Zielbereich aller Sportarten liefern. Schritte MUST je Tag den höheren Wert aus Tagesaktivität und Check-in nehmen; Wasser zählt auch 0 ml als Wert.

#### Scenario: Gewicht nur in einer Woche
- **GIVEN** Check-ins mit Gewicht nur in dieser Woche, nicht in der Vorwoche
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** zeigt das Gewicht den Durchschnitt ohne Änderung zur Vorwoche

### Requirement: Zusammenfassung in Sätzen

Das System SHALL bis zu drei sachliche Sätze in fester Reihenfolge bilden: Training, Ernährung, Gewicht; ein Satz MUST entfallen, wenn sein Bereich `null` ist oder nichts zu sagen hat. Die Texte MUST in Dart und C# je an einer Stelle stehen und der Fixture entsprechen. Die Sätze MUST im VoiceOver-Text der Karte „Deine Woche“ und in MCP `summary` stehen; Karte und Sheet zeigen sie nicht sichtbar.

#### Scenario: Volle Woche
- **GIVEN** 3 von 3 Trainingstagen, Volumen +8 %, ein neuer Rekord, Kalorienziel an 4 von 6, Protein an 5 von 6 Tagen, Gewicht −0,3 kg zur Vorwoche und Ziel auf Kurs
- **WHEN** die Zusammenfassung gebildet wird
- **THEN** lautet sie „3 von 3 Trainingstagen, Volumen +8 %, 1 neuer Rekord. Kalorienziel an 4 von 6 Tagen, Protein an 5 von 6. Gewicht −0,3 kg zur Vorwoche, auf Kurs.“

#### Scenario: Sätze nur für VoiceOver
- **GIVEN** eine Vorwoche mit Training und Ernährung
- **WHEN** der Nutzer Karte und Sheet ansieht
- **THEN** steht kein Satz sichtbar da, und VoiceOver liest die Sätze als Teil der Karte

### Requirement: Gleiche Wochenrückschau in App und Server

App und Server MUST für jeden Fall der Fixture `contracts/fixtures/week-review.json` (Version `week-review-v2`) dieselben Kennzahlen, Tageswerte und Sätze liefern. Die Fixture SHALL volle Woche, fehlende Tage, Ruhetag-Ziel, Grenzen ±10 % und 90 %, Vorwoche ohne Volumen, erste Ausführung, Gleichstand, Gewicht in nur einer Woche, Zeitumstellung und eine Woche ohne Daten abdecken.

#### Scenario: Fixture der Wochenrückschau
- **GIVEN** die Fixture `week-review.json`
- **WHEN** die Tests der App und des Servers sie berechnen
- **THEN** ergeben beide dieselben Kennzahlen, Tageswerte und Sätze

### Requirement: Sheet Wochenrückschau

Das Sheet „Wochenrückschau“ SHALL mit der Vorwoche starten und Zeitraum, ‹ ›, den Tagesstreifen mit Tagesauswahl und die Abschnitte Training, Ernährung, Gewicht, Cardio, Schritte, Wasser mit Icon, Leitzahl und, wo es ein Ziel gibt, Skala zeigen; ohne Daten „Keine Daten“, eine Woche ohne Daten nur „Keine Einträge in dieser Woche“. › MUST bei der Vorwoche, ‹ bei der ersten Woche mit Daten deaktiviert sein. Die Werte MUST aus lokalen Daten kommen und beim nächsten Anzeigen aktuell sein.

#### Scenario: Blättern
- **GIVEN** Daten seit drei Wochen vor der Vorwoche
- **WHEN** der Nutzer das Sheet öffnet und dreimal ‹ tippt
- **THEN** zeigt es die erste Woche mit Daten, ‹ ist deaktiviert und die laufende Woche ist nie erreichbar

#### Scenario: Offline nachgetragen
- **GIVEN** das Gerät ist offline und der Nutzer trägt für den Mittwoch der Vorwoche eine Mahlzeit nach
- **WHEN** er das Sheet erneut öffnet
- **THEN** zählt der Mittwoch als erfasster Tag

#### Scenario: Abschnitte mit Skala
- **GIVEN** eine Woche mit 3 Trainingstagen bei Wochenziel 4
- **WHEN** der Nutzer das Sheet öffnet
- **THEN** zeigt der Abschnitt Training ein Icon, die Leitzahl „3/4“ und eine Skala zum Wochenziel, darunter Trainings, Sätze und Volumen

### Requirement: Barrierefreie Wochenrückschau

VoiceOver MUST die Karte als ein Element mit Titel, Zeitraum, Sätzen und Trainingstagen als Taste lesen, × als eigenes Element, jeden Abschnitt des Sheets als ein Element und jede Tagesspalte als Taste mit den Werten des Tages und Auswahlzustand. Ab Textskalierung > 1,5 MUST die Karte ihre Kacheln einspaltig zeigen; bis 2,0 MUST nichts überlaufen. Farbe MUST NOT allein Information tragen.

#### Scenario: Große Schrift
- **GIVEN** Textgröße 2,0
- **WHEN** der Nutzer Karte und Sheet öffnet
- **THEN** läuft kein Text über, die Kacheln stehen untereinander und das Sheet zeigt alle Werte

#### Scenario: Tagesspalte mit VoiceOver
- **GIVEN** VoiceOver ist aktiv und am Montag gab es ein Training und 8.432 Schritte
- **WHEN** der Fokus auf die Montagsspalte des Streifens fällt
- **THEN** liest VoiceOver „Montag, 23. November: 1 Training, 8.432 Schritte“ als Taste

### Requirement: Tageswerte der Woche

Die Rückschau SHALL `days` mit genau sieben Tagen Montag bis Sonntag liefern: Datum, Trainings (wie `training.workouts`, 0 = keines), kcal und Protein ganzzahlig, Status Kalorien und Protein (`hit`, `missed`, `noTarget`, Regeln wie die Wochenzählung), Schritte (höherer Wert, 0 ist ein Wert) und Cardiominuten (Sekunden je Starttag, halbe Minute rundet auf). Ohne Eintrag MUST der Wert `null` sein, nie 0.

#### Scenario: Tag ohne Ernährungseintrag
- **GIVEN** ein Tag der Woche ohne Ernährungseintrag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** sind an diesem Tag `kilocalories`, `proteinGrams`, `calories` und `protein` `null`

#### Scenario: Zwei Trainings an einem Tag
- **GIVEN** zwei beendete Krafttrainings am selben lokalen Tag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** hat dieser Tag `workouts` 2 und zählt einmal in `trainingDays`

#### Scenario: Fehlendes Protein bei Proteinziel
- **GIVEN** ein Ernährungstag ohne Proteinangabe und ein Proteinziel an diesem Tag
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist `protein` an diesem Tag `missed` und `proteinGrams` `null`

#### Scenario: Ernährungstag ohne Ziel
- **GIVEN** ein Ernährungstag ohne gültige Zielversion
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** sind `calories` und `protein` an diesem Tag `noTarget`

#### Scenario: Konsistenz mit den Wochenwerten
- **GIVEN** eine beliebige Woche
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** ist die Zahl der Tage mit `workouts > 0` gleich `trainingDays`, mit `calories` `hit` gleich `caloriesHitDays`, mit `calories` `hit` oder `missed` gleich `caloriesTargetDays` (Protein ebenso), mit Schritten gleich `steps.days` und mit kcal gleich `loggedDays`

### Requirement: Tagesstreifen

Das Sheet SHALL einen Tagesstreifen mit den Zeilen Training, Kalorien, Protein, Schritte und Cardio und den Spalten Montag bis Sonntag zeigen; Zeilen eines Bereichs, der in der Woche `null` ist, MUST entfallen. Ziele MUST `hit`, `missed`, `noTarget` und nicht erfasst durch die Form unterscheiden; Schritte und Cardio MUST Stufe 1–4 relativ zum Wochenmaximum zeigen, ein Tag ohne Wert bleibt leer.

#### Scenario: Stufen relativ zur Woche
- **GIVEN** Schritte 2.000, 8.000 und 12.000 an drei Tagen und keine an den übrigen
- **WHEN** das Sheet den Streifen zeigt
- **THEN** stehen die drei Tage in Stufe 1, 3 und 4 und die übrigen Zellen sind leer

#### Scenario: Woche nicht lesbar
- **GIVEN** die Woche hat keine Tageswerte, weil die Daten nicht gelesen werden konnten
- **WHEN** das Sheet sie zeigt
- **THEN** erscheint kein Streifen, und die übrige Anzeige folgt den Wochenwerten

### Requirement: Tagesauswahl

Tippen auf eine Spalte des Tagesstreifens SHALL den Tag markieren und darunter seine Werte zeigen; ein Tag ohne Daten zeigt „Keine Einträge“. Erneutes Tippen auf denselben Tag oder ein Wochenwechsel MUST die Auswahl aufheben.

#### Scenario: Tag wählen
- **GIVEN** am Montag ein Training und 2.310 kcal mit getroffenem Kalorienziel
- **WHEN** der Nutzer auf die Montagsspalte tippt
- **THEN** ist der Montag markiert und unter dem Streifen steht „Mo., 23. Nov. · 1 Training · 2.310 kcal (Ziel getroffen)“

#### Scenario: Auswahl aufheben
- **GIVEN** der Montag ist gewählt
- **WHEN** der Nutzer erneut auf den Montag tippt oder die Woche wechselt
- **THEN** ist kein Tag markiert und keine Detailzeile sichtbar

### Requirement: Aktive Cardio-Dauer in der Rückschau

Die Cardio-Dauer der Woche (`totalMinutes`) und die Cardiominuten der Tage MUST die aktive Dauer der Einheiten sein: Ende minus Start abzüglich gespeicherter Pausen. App und Server MUST dieselbe Regel nach der Fixture `week-review.json` rechnen.

#### Scenario: Einheit mit Pause
- **GIVEN** in der Woche eine Einheit von 25:00 Uhrzeit mit einer Pause von 2:20
- **WHEN** die Wochenrückschau berechnet wird
- **THEN** zählt die Einheit mit 22:40, also 23 Cardiominuten an ihrem Starttag

### Requirement: Wochenserie in der Rückschau

In einer Woche mit Wochenziel SHALL der Abschnitt Training als letzte Zeile „Wochenziel in Folge“ mit der Serie bis zu ihrem Ende zeigen, ab 2 Wochen („6 Wochen“). Eine Woche unter dem Ziel mit Pausentag MUST dort „Pause“ nennen, ab 2 Wochen „Pause · 6 Wochen“. Die Sätze der Zusammenfassung und geteilte Seiten MUST NOT Serie oder Pause nennen.

#### Scenario: Serie bis zu einer alten Woche
- **GIVEN** acht erreichte Wochen in Folge
- **WHEN** der Nutzer drei Wochen zurückblättert
- **THEN** steht dort „Wochenziel in Folge“ mit „5 Wochen“

#### Scenario: Pausierte Woche ohne Training
- **GIVEN** eine Woche mit Ernährungsdaten, ohne Training, ganz in einer Pause, davor sechs erreichte Wochen
- **WHEN** der Nutzer sie öffnet
- **THEN** zeigt der Abschnitt Training „Pause · 6 Wochen“ statt „Keine Daten“
