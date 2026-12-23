# Design

## Context

`_onActiveWorkoutChanged` lädt nur neu, wenn sich die `workoutId` gegenüber `_activeWorkoutId` geändert hat. Das Feld `late String? _activeWorkoutId = widget.activeWorkout.active?.workoutId;` wird erst dort zum ersten Mal gelesen. Alt und neu sind dann gleich.

## Decisions

- Feld ohne `late` und ohne Initialisierer, Zuweisung in `initState` vor `addListener`. `didUpdateWidget` weist bereits zu und bleibt. Alternative: bei jeder Meldung neu laden; verworfen, weil der Controller auch bei Satzänderungen meldet.
- Der Test prüft „Heute erledigt: Push A“. „Läuft: Push A“ verschwindet auch ohne Fix, weil die Karte dem Controller direkt zuhört.
- Die Regel gilt nur für Vergleichswerte von Listenern. Ein allgemeines Verbot von `late` mit Initialisierer wäre zu weit: Formular- und Anzeigewerte sind unkritisch.
- Die Testregeln stehen als Unterpunkte unter `tester.runAsync(f)`; „Das gilt auch für ein reines Lesen …“ bleibt dort letzter Unterpunkt.

## Risks / Trade-offs

- Die Regel ist nicht maschinell geprüft → der Test sichert die betroffene Stelle, Reviews den Rest.
