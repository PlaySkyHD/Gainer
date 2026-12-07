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
- Streifenzellen sind einfache `DecoratedBox`-Quadrate fester Größe (nicht mit der Schrift skaliert); Stufenfarben über `trainingHeatmapColor` wie die Trainings-Heatmap. Spalten nutzen `Expanded`; im Sheet sind sie mindestens 44 pt breit. Die längste Beschriftung („Kalorien“, Geist 12 pt) ist 44,5 pt breit; mit 4 pt Abstand und einem Streifenrand von 14/2 pt bleiben die Spalten ab 390 pt Bildschirmbreite (Sheet-Rand 2 × 8 pt) bei mindestens 44 pt. Die reine Funktion `weekReviewStripStacked` entscheidet: über Textskalierung 1,5 Beschriftung über der Zeile, sonst nur, wenn tippbare Spalten schmaler als 44 pt würden.
- Tagesauswahl liegt im State des Sheets; Wochenwechsel setzt sie zurück. Haptik über `GainerHaptics.selection()`.
- Skalen behalten ihren State beim Wochenwechsel: keine wochenabhängigen Keys auf Abschnitten oder Skalen.

## Bewegung

Nur die vorhandenen Bausteine: `GainerScale(animateFromZero: true)` bzw. `GainerProgressBar(animateFromZero: true)`; `GainerReadout`-Überblendung. Streifen und Detailzeile statisch.

## Risiken

- Schmale Geräte (iPhone SE, mini: 375 pt) unterschreiten bei Beschriftung links 44 pt je Spalte; dort steht die Beschriftung im Sheet auch bei normaler Schrift über der Zeile. Auf der Karte sind die Zellen nicht tippbar, die Beschriftung bleibt links.
- Der Schlüssel einer Leitzahl ist eine feste Kennung je Kennzahl (`training-days`, `calories` …), nicht die Beschriftung, damit Skalen beim Wochenwechsel ihren Zustand behalten.
