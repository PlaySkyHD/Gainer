## Context

Der Übungstyp steht als Snapshot im Trainingsblock. Vollständigkeit prüfen App, Server (auch als SQL) und Uhr. Unbekannte Typen brechen in älteren Apps das Lesen ab.

## Decisions

- **Messart statt Typlisten:** `ExerciseTypes.MeasureOf` bzw. `ExerciseKind.measure` (`repetitions`, `duration`, `carry`). Verzweigungen fragen die Messart; neue Typen brauchen dann eine Stelle.
- **Ein `carry`-Typ mit Strecke oder Dauer** statt zweier Typen: Der Nutzer entscheidet je Satz, was er misst. Verworfen: getrennte Typen, weil die Wahl vor dem Training fiele.
- **Eigene Kennzahlen** `maxDuration`, `maxDistance`, `maxLoad` neben den bestehenden. Dadurch vergleicht nichts Wiederholungen mit Sekunden, und alte Rekorde bleiben gleich. `maxLoad` ist eingetragenes Gewicht × Gewichtsfaktor ohne Körpergewicht.
- **Bester Satz:** Gewicht, Strecke, Dauer in dieser Reihenfolge; bei Gleichstand der erste. Richtung nur, wenn beide oder keiner eine Strecke haben.
- **Analyse:** Eine Übung, deren jüngster erfasster Block im Zeitraum nicht in Wiederholungen misst, fehlt in den Übungsanalysen. Ihre Sätze zählen in `workingSets` der Woche. 1RM-Regeln sind nicht übertragbar, eine belegte Regel fehlt.
- **Wiederholen** nimmt den aktuellen Katalogtyp, sonst den Snapshot.
- **Katalog für ältere Apps:** `GET /api/v1/exercises?protocolVersion=`; ohne Wert oder unter `SyncProtocol.TimedSetsVersion` werden neue Typen auf den alten abgebildet. Verworfen: Übungen weglassen, denn ihre IDs stehen in Plänen und Trainings.
- **Server speichert unpassende Werte**, rechnet sie aber nicht. Eine Ablehnung würde ein Training dauerhaft in der Warteschlange halten. MCP-Schreibtools lehnen ab, weil der Assistent sofort korrigieren kann.
- **Stoppuhr** lebt nur im Sheet, rechnet mit Zeitstempeln und schreibt erst beim Übernehmen. Der Pausentimer endet beim Start.

## Risks

- Ältere Apps können bis zum Update keine Trainings synchronisieren. Das entspricht früheren Sprüngen; wartende Änderungen bleiben erhalten.
- Die geteilte Swift-Logik der Uhr prüft `scripts/check_shared_swift.sh`; Übertragung und Views belegt erst der CI-Job `ios-simulator`.
- Das Zielsignal der Stoppuhr kommt nur, solange die App im Vordergrund ist; eine Mitteilung bei gesperrtem Gerät gibt es nicht.

## Migration

Neue Spalten `DurationSeconds` und `DistanceMeters` mit Grenzen, erweiterte Typliste, `UpdateData` für 19 Katalogübungen. Keine Änderung an `workout_sets` und `workout_exercises`.
