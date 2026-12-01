# Design

## Sportarten

Eine Tabelle in Server und App (Wire-Name, Label, Symbol, Leistung, Indoor, HealthKit-Typ, Strava-`sport_type`), Wire-Namen wie in `EnergyActivityKinds`. Ohne Leistung (`Walking`, `Running`, `Elliptical`, `StairStepper`) lehnt der Server `averagePowerWatts` mit `validation_failed` ab; die App blendet das Feld aus und sendet bei diesen Arten nie Leistung.

## Protokoll

Die nächste freie Version auf `origin/main` ist 9 (#413 hat 8 genommen). `CardioSession` bekommt Mindestprotokoll 9 statt 4. Folge: Ein Gerät mit Protokoll 8 eines Kontos mit Cardio-Einheiten muss aktualisieren, auch wenn alle Einheiten Rad-Ergometer sind. Das ist die vom Issue festgelegte, sichere Variante: alte Apps werfen bei jeder unbekannten Sportart (`CardioActivityType.fromWireName`) und kämen sonst bei der ersten Laufeinheit nicht mehr weiter.

## Zuletzt genutzte Sportart

Lokal in `CardioPreferenceValues.lastActivityType` (Wire-Name, unbekannte Werte fallen auf `IndoorCycling` zurück). Gesetzt beim Start einer Einheit, wie Vorlage und Zielbereich. Vorlagen bleiben geräteunabhängig.

## Statistik-Filter

Der Filter steht oben im Cardio-Bereich der Statistik und gilt für alle Karten darunter (Wochen, Aerobe Form, Erholung). Er erscheint nur, wenn Einheiten mehr als einer Sportart vorliegen; Standard ist die zuletzt genutzte Sportart, falls sie Einheiten hat, sonst die Sportart der neuesten Einheit. „Aerobe Form“ erscheint nur bei Arten mit Leistung.

## HealthKit

Zuordnung als reine Funktion in Swift. Distanzproben nur, wo iOS 17 einen passenden Typ hat: `distanceCycling` (Rad) und `distanceWalkingRunning` (Laufen, Gehen). Bei anderen Arten trägt nur das Workout die Gesamtdistanz. Die Cardio-Berechtigung fragt zusätzlich `distanceWalkingRunning` an; `workoutType` deckt alle Workout-Arten ab.

## Strava

TCX-Sport `Biking` (Rad), `Running` (Laufen), sonst `Other`; danach `sport_type` laut Tabelle (Rad bleibt `null`, wie bisher). `trainer` nur bei Indoor-Arten.
