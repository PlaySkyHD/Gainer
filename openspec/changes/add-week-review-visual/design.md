# Design

Quelle: Issue #755 (Design, Akzeptanzkriterien) und Entscheidungen in #751. Hier nur die Umsetzungsentscheidungen.

## Darstellung als reine Funktionen

`week_review_visuals.dart` enthält ohne Flutter-Abhängigkeit über Modelltypen hinaus:

- `weekReviewLevel(int? value, int max)`: `null` → `null` (leere Zelle); sonst `max > 0 ? clamp(ceil(4·v/max), 1, 4) : 1`.
- `WeekReviewCellKind` für Zielstatus: `hit` (gefüllt Akzent), `missed` (Umriss), `noTarget` (gefüllt neutral), `empty` (blasser Rand). Die Form unterscheidet, nicht nur die Farbe.
- `weekReviewStripRows(review)`: Zeilen Training, Kalorien, Protein, Schritte, Cardio; eine Zeile entfällt, wenn ihr Bereich in der Woche `null` ist (Kalorien und Protein gehören zu `nutrition`). Ist `days` nicht genau sieben lang (Lesefehler liefert eine leere Liste, #754), entfällt der Streifen ganz.
- Kacheln (`weekReviewTiles`) und Texte der Tagesdetailzeile und VoiceOver-Labels als reine Funktionen, damit Unit-Tests Formulierungen prüfen.

## Widgets

- Kachel und Streifen als eigene Widgets in `week_review_tiles.dart` und `week_review_strip.dart`; Karte und Sheet setzen sie zusammen.
- Streifenzellen sind einfache `DecoratedBox`-Quadrate fester Größe (nicht mit der Schrift skaliert); Stufenfarben über `trainingHeatmapColor` wie die Trainings-Heatmap. Spalten nutzen `Expanded`; das Sheet verlangt Spaltenbreite ≥ 44 pt (bei 7 Spalten und üblicher Breite gegeben, Beschriftung steht ab > 1,5 über der Zeile, damit die Spalten nicht schmaler werden).
- Tagesauswahl liegt im State des Sheets; Wochenwechsel setzt sie zurück. Haptik über `GainerHaptics.selection()`.
- Skalen behalten ihren State beim Wochenwechsel: keine wochenabhängigen Keys auf Abschnitten oder Skalen.

## Bewegung

Nur die vorhandenen Bausteine: `GainerScale(animateFromZero: true)` bzw. `GainerProgressBar(animateFromZero: true)`; `GainerReadout`-Überblendung. Streifen und Detailzeile statisch.

## Risiken

- Zellen bei sehr schmalen Geräten: Mindestbreite 320 pt − Ränder ergibt etwa 40 pt je Spalte auf der Karte; auf der Karte sind Zellen nicht tippbar, das 44-pt-Ziel gilt nur im Sheet, dessen Zeilenbeschriftung bei schmaler Breite mehr Platz braucht. Das Sheet setzt deshalb die Zeilenbeschriftung über die Zeile, sobald die Spalten sonst unter 44 pt fielen.
