# Design

Die fachlichen Entscheidungen kommen aus Issue #842: Abschnitte „Entscheidungen“ und „Design“, dazu die vom Nutzer am 2026-12-10 bestätigten App-Ansichten 10 und 11 aus #824. Dieses Dokument hält die technischen Entscheidungen der Umsetzung fest. Alles Übrige gilt unverändert aus #824: Token, Seite, Header, Logs, Grenzen, Verwaltung, MCP und Regeln.

## Kontext

- `ShareSnapshotBuilder` ist der einzige Schreiber von Momentaufnahmen.
  - Das Training kommt aus `IShareTrainingSource` und `ShareWorkoutSnapshots`.
  - Der Tag kommt aus denselben MCP-Tool-Klassen, die auch der Assistent nutzt. So rechnen Seite, App und Assistent gleich.
- Bausteine im Bestand:
  - Wochenrückschau: `IWeekReviewQueries`, `WeekReviewCalculator` (week-review-v2).
  - Training: `TrainingTrends.Entries`, `TrainingStatistics` (effektives Gewicht, 1RM nach Epley), `MuscleVolume`, `TrainingHeatmap` (Quartile).
  - Körperziel: `BodyGoalProgressCalculator`.
  - Ernährung: die Tool-Ergebnisse von `get_nutrition_days` (Einträge, Summen, geltendes Ziel mit Ausgleich), höchstens 31 Tage.

## Entscheidungen

### Datenmodell und Prüfung

- `ShareLinkKind` bekommt `Week` und `Month`, auf dem Draht `week` und `month`.
- `LocalDate` hält den Montag bzw. den Monatsersten. Es gibt keine neuen Spalten.
- Die Migration `ShareLinksWeekMonth` ersetzt drei Prüfbedingungen:
  - `CK_share_links_kind`: vier Arten.
  - `CK_share_links_target`: Woche und Monat brauchen wie der Tag nur `LocalDate`.
  - `CK_share_links_meals`: Mahlzeiten sind für Tag, Woche und Monat erlaubt.
- Prüfungen in `ShareLinkRules.Validate`:
  - Montag bzw. Monatserster, sonst 400 `share_link_invalid`.
  - Notizen werden für Woche und Monat auf `false` gesetzt, weil die Seiten keine Notizen zeigen.
- Ob der Zeitraum abgeschlossen ist, prüft der Builder mit dem heutigen lokalen Tag (Europe/Berlin):
  - Woche: Der Montag plus 7 Tage liegt nicht nach heute, wie `get_week_review`.
  - Monat: Der Erste des Folgemonats liegt nicht nach heute.
  - Sonst kommt 400 `share_link_invalid` mit eigener Meldung.
- Ein Zeitraum ohne Training, Cardio, Ernährungseintrag, Schritte und Gewicht ergibt 404 mit dem neuen Code `share_link_period_empty`. Die App unterscheidet ihn vom leeren Tag.

Verworfen: Eigene Spalten für Wochen- und Monatsbezug. Sie hätten keinen Nutzen, das Issue legt `LocalDate` fest.

### Momentaufnahme

- `ShareSnapshot` bekommt die optionalen Teile `Week` (`SharedWeek`) und `Month` (`SharedMonth`).
  - `Workouts` bleibt leer.
  - `schemaVersion` bleibt 1: Die Teile sind additiv, alte Momentaufnahmen und ihre Seiten bleiben gleich.
- Die Momentaufnahme hält strukturierte Werte. Die Sätze in Kopf, Befunden und „Kurz erklärt“ baut die Seite aus diesen Werten.
  - Was ein Schalter ausblendet, fehlt im JSON: Lebensmittelnamen, Gewicht, g/kg-Werte, Gewichtsabschnitt, Gewichtsbefunde und Zielkorridor.
- Die Rechnung liegt rein in Core:
  - `ShareWeekSnapshots.Build(ShareWeekInput)` und `ShareMonthSnapshots.Build(ShareMonthInput)`.
  - Unit-Tests mit einer Fixture-Woche und einem Fixture-Monat in C#.
  - Eine gemeinsame Fixture unter `contracts/fixtures` entfällt, weil die App diese Werte nicht rechnet.
- Der Builder in der Api sammelt die Eingaben und reicht sie an diese Funktionen.

### Quellen

- Neu: `IShareTrainingSource.PeriodAsync(from, through, timeZone)` liefert in einer Repeatable-Read-Transaktion:
  - die beendeten, nicht gelöschten Trainings mit Start im Zeitraum, mit Titel, Blöcken, Energie (`EnergyKcal`, `EnergyMethod` aus #820) und Plan;
  - die Faktoren und Muskeln der Übungen;
  - die Check-in-Gewichte bis zum letzten Tag (für das effektive Gewicht).
- Woche:
  - `IWeekReviewQueries.InputAsync` und `WeekReviewCalculator` für Bestwerte, Volumen gegenüber der Vorwoche, Eiweiß-Treffer (≥ 90 % wie die Wochenrückschau) und Schritte.
  - `get_nutrition_days` für Einträge, Makros und geltendes Ziel je Tag.
  - `list_cardio_sessions` für Art, Dauer, Distanz und Energie.
  - `PeriodAsync` für Titel, Energie, Muskeln und Volumen je Training.
- Monat:
  - `PeriodAsync`, `get_nutrition_days` (höchstens 31 Tage passen) und `list_cardio_sessions`.
  - `list_check_ins` mit Gewichten ab 30 Tage vor Monatsbeginn, für den 7-Tage-Schnitt und das Gewichtstempo.
  - `IBodyTrackingQueries` für das Körperziel, das am letzten Tag des Monats galt.

### Regeln der Woche

- Ohne Körpergewicht:
  - Blöcke von Übungen mit Körpergewichtsanteil fallen aus Volumen und Vorwochenvergleich. Dafür rechnet `WeekReviewCalculator` die Wochenrückschau mit gefilterten Trainings neu.
  - Von ihren Bestwerten bleibt nur „Wiederholungen“, wie bei #824.
- Kalorienstatus je Tag: „im Ziel“, wenn die Abweichung höchstens 5 % des Tagesziels beträgt, sonst „darunter“ oder „darüber“. Tage ohne Eintrag haben keinen Status.
- „Kurz erklärt“:
  - Kalorien: Ø der erfassten Tage, Ø Ziel und Summe der Abweichung über die erfassten Tage mit Ziel. Dazu „rund x g Körperfett“: Abweichung / 7.700 kcal je kg, auf 10 g gerundet.
  - Eiweiß: Ø und die Tage unter 90 % des Ziels mit Wert.
  - Kohlenhydrate: Ø und der Tag mit dem höchsten Wert, dazu die Trainingstitel dieses Tags.
  - Fett: Ø mit Ø Ziel.
  - Erfasst:
    - Tage mit Einträgen;
    - Ø Mahlzeiten je erfasstem Tag, gezählt als verschiedene Mahlzeitarten;
    - Median der ersten und der letzten Uhrzeit. Ein Eintrag ohne Uhrzeit nimmt die Standardzeit seiner Mahlzeit.
  - Jede Zeile fehlt ohne Daten. Tage ohne Eintrag zählen nie als 0.
- Eiweißquellen:
  - Eiweiß je Produktname (ohne Marke) über die Woche bzw. den Monat, die acht größten plus „Sonstiges“. Der Monat zeigt sie als eigenen Abschnitt nach „Ernährung im Schnitt“, damit sein Schalter „Eiweißquellen“ eine Wirkung hat.
  - Die Mahlzeitenzahl zählt verschiedene Paare aus Tag und Mahlzeit.
  - Die Überschrift nennt den Anteil der drei größten Quellen am gesamten Eiweiß.
- Muskeln der Woche:
  - `MuscleVolume.FromWorkouts` über alle Trainings der Woche.
  - Überschrift „x von y Muskeln im Bereich von 10 bis 20 Sätzen“: y sind die trainierten Muskeln (mehr als 0 Sätze), x die mit Stufe „10–20“.
- g/kg nur mit Körpergewicht: Ø Eiweiß geteilt durch den Ø der Wiegungen der Woche. Ohne Wiegung entfällt der Wert.
- Einheiten:
  - Krafttraining und Cardio nach Start, mit Volumen bzw. Distanz und Energie mit Herkunft.
  - Die Herkunft ist beschriftet wie in der App (`unit_energy_text.dart`), ohne Energie „keine Angabe“.
  - Ohne Körpergewicht entfällt das Volumen einer Einheit mit Körpergewichtsübungen nicht ganz. Die Seite nennt dann „ohne Körpergewichtsübungen“.
- Kopf:
  - „KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen“.
  - „Läufe“ heißt es nur, wenn alle Cardio-Einheiten Laufen sind, sonst „Cardio-Einheiten“.
  - Die Eiweißzahl nennt erfasste Tage mit Ziel als Nenner, wie die Wochenrückschau.

### Regeln des Monats

- Kalender:
  - Monatsraster Mo–So.
  - Krafttraining als Fläche in vier Stufen. Die Stufen sind Quartile des Tagesvolumens im Monat, Regel wie `TrainingHeatmap.Bounds` und `Level`.
  - Cardio als Punkt.
- Volumen je Woche: Kalenderwochen, die den Monat berühren, mit kg und km der Tage innerhalb des Monats.
- Grundübungen:
  - Die fünf Übungen mit den meisten Arbeitssätzen im Monat.
  - 1RM ca. ist der beste Satz der ersten und der letzten Einheit im Monat (Epley, effektives Gewicht), dazu die Änderung in %.
  - Mit nur einer Einheit gibt es keine Änderung.
  - Ohne Körpergewicht zählen nur Übungen ohne Körpergewichtsanteil.
- Befunde:
  - Stärkste Steigerung: die Grundübung mit der höchsten positiven Änderung.
  - Regelmäßigkeit: Einheiten (Kraft und Cardio) je Woche, also Einheiten / (Tage im Monat / 7), auf eine Stelle gerundet.
  - Gewichtstempo nur mit Körpergewicht und Ziel: `BodyGoalProgressCalculator.Evaluate` am letzten Tag des Monats.
- Gewicht:
  - Je Tag zählt der höchste Wert, wie beim Körperziel.
  - Die 7-Tage-Linie hat an jedem Wiegetag im Monat den Ø der Wiegungen der 7 Tage bis dahin.
  - „Ø 7 Tage“ ist der letzte Linienwert, die Änderung im Kopf ist der letzte minus der erste Linienwert im Monat.
- Zielkorridor:
  - Aufbau und Diät: Band zwischen Start- und Zielgewicht. Mit Zieldatum kommt die geplante Linie vom Start zum Ziel dazu.
  - Halten: Linie am Zielgewicht.
- Ernährung im Schnitt: Ø Kalorien und Makros der erfassten Tage mit Ø Ziel und „an x von y Tagen erfasst“.
- Kopf: „November: 15 Trainings, 8 Läufe“, mit Körpergewicht dazu „, 0,8 kg zugelegt“ bzw. „abgenommen“. Unter 0,1 kg heißt es „Gewicht gehalten“.

### Seite

- Neue Dateien `SharePageWeek.cs` und `SharePageMonth.cs`.
  - Die Muskelliste aus `SharePageWorkout` nimmt dafür eine Liste und eine Überschrift an.
  - Neue SVG-Bausteine kommen in `SharePageSvg`: gestapelte Tagesbalken, Monatskalender, Wochenbalken, Gewichtslinie mit Korridor.
- CSS und Skript bleiben je eine Datei. Der CSP-Hash ändert sich mit dem Stil automatisch.
- `og:description` lautet „Woche · 30. Nov. – 6. Dez. 2026“ bzw. „Monat · November 2026“.
- „Enthalten“ im Fuß:
  - Woche: Training, Kalorien, Makros, Muskelübersicht, Einheiten.
  - Monat: Kalender, Volumen, Grundübungen, Ernährung.
  - Bei beiden mit Schalter dazu „Eiweißquellen“ und „Körpergewicht“.
- „Ausgeblendet“ nennt „Eiweißquellen“ bzw. „Körpergewicht“, aber keine Notizen.

### App

- `ShareLinkKind` bekommt `week` („Woche“) und `month` („Monat“).
  - Der Mahlzeitenschalter heißt dort „Eiweißquellen“.
  - „Notizen“ fehlt.
- Neue Fehlerart `emptyPeriod` mit eigenem Text.
- Eingänge:
  - Woche: Taste „Woche als Link teilen“ als letzte Gruppe der Wochenrückschau. Die Wochenrückschau zeigt nur abgeschlossene Wochen. Eine Woche nur mit Wasser zeigt die Taste nicht (`WeekReview.hasShareableData`), weil der Server sie als leer ablehnt.
  - Monat: Kompaktes Teilen-Symbol im Kopf der Monatsansicht, VoiceOver „Monat als Link teilen“. Nur sichtbar, wenn der angezeigte Monat vor dem heutigen liegt. Mit dem Symbol rückt „Heute“ in eine eigene Zeile, bei Textgröße über 1,3 auch das Symbol; so hat der Monatsname nie weniger Platz als ohne Symbol.
- Beide brauchen eine angemeldete Sitzung mit Server. `mobile_shell.dart` reicht `ShareLinkFeature` an Kalender und Trainings-Tab weiter.

## Risiken

- Größe: Ein Monat hat höchstens 31 Tage mit Werten und fünf Grundübungen. Woche und Monat haben höchstens neun Eiweißquellen. Die Grenze von 256 KB bleibt weit entfernt; der Builder prüft sie weiter.
- Rechenzeit: Zwei Abfragen der Wochenrückschau (mit und ohne Körpergewichtsübungen) rechnen nur in Core neu, die Daten lädt der Builder einmal.
